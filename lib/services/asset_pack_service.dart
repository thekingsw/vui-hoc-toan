import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'asset_logic.dart';
import 'data_update_service.dart' show contentBaseUrl;
import 'database_service.dart';

/// Gói asset tải về (phase event): ảnh + nhạc nền không còn nằm
/// trong APK mà tải từng file từ máy 92 qua /sync/assets/, kiểm
/// sha256 từng file, lưu vào thư mục tài liệu của app
/// (`asset_pack/`), giữ nguyên cấu trúc đường dẫn asset path.
///
/// - Tải từng file (không zip): cập nhật lẻ được, lỗi file nào tải
///   lại file đó, có tiến trình theo dung lượng, không thêm
///   dependency.
/// - File tải về ghi `.part` rồi đổi tên — đứt giữa chừng không làm
///   hỏng file cũ.
/// - Version gói đã tải lưu ở settings.asset_pack_version (DB v22).

/// Tiến trình tải gói asset cho màn tải.
class AssetDownloadProgress {
  const AssetDownloadProgress({
    required this.downloadedBytes,
    required this.totalBytes,
    required this.doneFiles,
    required this.totalFiles,
  });

  final int downloadedBytes;
  final int totalBytes;
  final int doneFiles;
  final int totalFiles;

  double get fraction => assetDownloadProgress(downloadedBytes, totalBytes);
}

/// Kết quả một lần kiểm tra/tải gói asset.
class AssetPackResult {
  const AssetPackResult({
    required this.ready,
    required this.localVersion,
    required this.errors,
    this.remoteVersion,
    this.downloadedFiles = 0,
  });

  /// Gói trên máy đủ dùng (đã có version + đủ file của manifest đó).
  final bool ready;

  /// Version gói trên máy sau lần kiểm tra này.
  final int localVersion;

  /// Version gói trên server (null = không tải được manifest).
  final int? remoteVersion;

  final List<String> errors;
  final int downloadedFiles;
}

class AssetPackService {
  AssetPackService(
    this._db, {
    Directory? rootOverride,
    http.Client? client,
    this.manifestTimeout = const Duration(seconds: 3),
  })  : _rootOverride = rootOverride,
        _client = client;

  final AppDatabase _db;
  final Directory? _rootOverride;
  final http.Client? _client;

  /// Hạn chờ tải manifest từ server. Ngắn để splash không bao giờ
  /// treo lâu khi điện thoại ngoài mạng Tailscale / máy 92 chậm
  /// (trước đây không có timeout, chờ tới timeout TCP của hệ điều
  /// hành — hàng chục giây).
  final Duration manifestTimeout;

  Directory? _root;

  /// Thư mục gốc gói asset trên điện thoại (cache sau lần đầu).
  Future<Directory> packRoot() async {
    if (_root != null) return _root!;
    final base = _rootOverride ?? await getApplicationDocumentsDirectory();
    _root = Directory(p.join(base.path, 'asset_pack'));
    return _root!;
  }

  /// File thật trên máy của một asset path, hoặc null nếu đường dẫn
  /// không an toàn / file chưa có.
  Future<File?> fileFor(String assetPath) async {
    final root = await packRoot();
    final local = assetLocalPath(root.path, assetPath);
    if (local == null) return null;
    final f = File(local);
    return await f.exists() ? f : null;
  }

  /// Đồng bộ: file đã biết sẵn (sau khi tải xong app giữ danh sách
  /// đường dẫn trong bộ nhớ — xem [AssetPackCache]).
  static File? cachedFile(String assetPath) => AssetPackCache.fileFor(assetPath);

  Future<Map<String, String>> _localShaMap(List<String> paths) async {
    final root = await packRoot();
    final map = <String, String>{};
    for (final rel in paths) {
      final local = assetLocalPath(root.path, rel);
      if (local == null) continue;
      final f = File(local);
      if (await f.exists()) {
        map[rel] = sha256.convert(await f.readAsBytes()).toString();
      }
    }
    return map;
  }

  /// Tải manifest gói asset từ server; null nếu lỗi mạng/định dạng
  /// hoặc quá [manifestTimeout] không trả lời.
  Future<AssetPackManifest?> fetchRemoteManifest() async {
    try {
      final uri = Uri.parse(
          '${contentBaseUrl}assets_manifest.json?t=${DateTime.now().millisecondsSinceEpoch}');
      final resp = _client != null
          ? await _client
              .get(uri, headers: const {'User-Agent': 'toan-lop-5-app'})
              .timeout(manifestTimeout)
          : await http
              .get(uri, headers: const {'User-Agent': 'toan-lop-5-app'})
              .timeout(manifestTimeout);
      if (resp.statusCode != 200) return null;
      return parseAssetPackManifest(jsonDecode(utf8.decode(resp.bodyBytes)));
    } catch (_) {
      return null;
    }
  }

  /// Gói trên máy có đủ dùng không (có version + đủ file theo
  /// manifest local đã lưu khi tải xong). Kiểm tra tồn tại song
  /// song mọi file (gói ~261 file, kiểm tuần tự từng file làm
  /// splash chậm thêm).
  Future<bool> localReady() async {
    final version = await _db.assetPackVersion();
    if (version <= 0) return false;
    final manifest = await _readLocalManifest();
    if (manifest == null) return false;
    final root = await packRoot();
    final checks = await Future.wait([
      for (final f in manifest.files)
        () async {
          final local = assetLocalPath(root.path, f.path);
          return local != null && await File(local).exists()
              ? f.path
              : null;
        }(),
    ]);
    return assetPackReady(
      localVersion: version,
      expectedPaths: {for (final f in manifest.files) f.path},
      presentPaths: {for (final p in checks) if (p != null) p},
    );
  }

  /// Chuẩn bị gói asset ở splash. Trả true khi vào Home ngay được:
  /// gói trên máy đã đủ dùng — nạp cache file local rồi kiểm tra
  /// gói mới ở nền ([updateInBackground]), KHÔNG chờ mạng (server
  /// treo/lỗi cũng không làm splash đứng lâu). Trả false khi chưa
  /// có gói dùng được (cài mới / gói hỏng) — splash ở lại màn tải,
  /// trường hợp duy nhất được chặn.
  Future<bool> prepareForSplash() async {
    if (!await localReady()) return false;
    await AssetPackCache.refresh(await packRoot());
    unawaited(updateInBackground());
    return true;
  }

  /// Kiểm tra gói asset mới ở nền sau khi đã vào Home: có version
  /// mới thì tải nền (ghi .part rồi đổi tên nên không hỏng file
  /// đang dùng; [ensureAssets] tự refresh cache khi xong), lỗi
  /// mạng thì im lặng giữ gói cũ, lần mở app sau kiểm tra lại.
  /// Không bao giờ ném lỗi ra ngoài.
  Future<void> updateInBackground() async {
    try {
      final remote = await fetchRemoteManifest();
      if (remote == null) return;
      final localVersion = await _db.assetPackVersion();
      if (remote.version <= localVersion) return;
      await ensureAssets(knownRemote: remote);
    } catch (_) {
      // Mạng lỗi giữa chừng: giữ gói cũ, không báo gì.
    }
  }

  Future<AssetPackManifest?> _readLocalManifest() async {
    try {
      final root = await packRoot();
      final f = File(p.join(root.path, 'assets_manifest.json'));
      if (!await f.exists()) return null;
      return parseAssetPackManifest(jsonDecode(await f.readAsString()));
    } catch (_) {
      return null;
    }
  }

  /// Kiểm tra + tải gói asset mới nếu cần. Gọi [onProgress] sau mỗi
  /// file tải xong. Lỗi mạng: giữ gói cũ, ghi vào errors.
  /// [knownRemote]: manifest đã tải sẵn (luồng nền) để khỏi tải lại.
  Future<AssetPackResult> ensureAssets({
    void Function(AssetDownloadProgress)? onProgress,
    AssetPackManifest? knownRemote,
  }) async {
    final errors = <String>[];
    final localVersion = await _db.assetPackVersion();
    final remote = knownRemote ?? await fetchRemoteManifest();
    if (remote == null) {
      final ready = await localReady();
      if (!ready) {
        errors.add('Chưa tải được hình ảnh. Kiểm tra mạng rồi thử lại nhé!');
      }
      return AssetPackResult(
          ready: ready, localVersion: localVersion, errors: errors);
    }

    final localSha =
        await _localShaMap([for (final f in remote.files) f.path]);
    final todo = planAssetDownloads(remote, localSha);
    final totalBytes = todo.fold<int>(0, (s, f) => s + f.size);
    var doneBytes = 0;
    var doneFiles = 0;
    onProgress?.call(AssetDownloadProgress(
      downloadedBytes: 0,
      totalBytes: totalBytes,
      doneFiles: 0,
      totalFiles: todo.length,
    ));

    final root = await packRoot();
    for (final entry in todo) {
      final local = assetLocalPath(root.path, entry.path);
      if (local == null) {
        errors.add('Đường dẫn file lạ: ${entry.path}');
        continue;
      }
      try {
        final uri = Uri.parse('${contentBaseUrl}assets/${entry.path}');
        final resp = _client != null
            ? await _client
                .get(uri, headers: const {'User-Agent': 'toan-lop-5-app'})
                .timeout(const Duration(seconds: 60))
            : await http
                .get(uri, headers: const {'User-Agent': 'toan-lop-5-app'})
                .timeout(const Duration(seconds: 60));
        if (resp.statusCode != 200) {
          errors.add('${entry.path}: tải lỗi HTTP ${resp.statusCode}.');
          continue;
        }
        if (sha256.convert(resp.bodyBytes).toString() != entry.sha256) {
          errors.add('${entry.path}: file tải về bị hỏng (sai mã kiểm tra).');
          continue;
        }
        final target = File(local);
        await target.parent.create(recursive: true);
        final part = File('$local.part');
        await part.writeAsBytes(resp.bodyBytes, flush: true);
        await part.rename(local);
        doneFiles++;
        doneBytes += entry.size;
        onProgress?.call(AssetDownloadProgress(
          downloadedBytes: doneBytes,
          totalBytes: totalBytes,
          doneFiles: doneFiles,
          totalFiles: todo.length,
        ));
      } catch (_) {
        errors.add('${entry.path}: không tải được (mạng gián đoạn?).');
      }
    }

    if (errors.isEmpty) {
      // Đủ file: ghi manifest local + version.
      await root.create(recursive: true);
      await File(p.join(root.path, 'assets_manifest.json')).writeAsString(
          jsonEncode({
            'version': remote.version,
            'files': [
              for (final f in remote.files)
                {'path': f.path, 'sha256': f.sha256, 'size': f.size}
            ],
            'total_size': remote.totalSize,
          }));
      await _db.saveAssetPackVersion(remote.version);
    }

    final ready = errors.isEmpty ? true : await localReady();
    await AssetPackCache.refresh(root);
    return AssetPackResult(
      ready: ready,
      localVersion: errors.isEmpty ? remote.version : localVersion,
      remoteVersion: remote.version,
      errors: errors,
      downloadedFiles: doneFiles,
    );
  }
}

/// Danh sách file gói asset đang có trên máy, giữ trong bộ nhớ để
/// GameImage tra đồng bộ khi vẽ (tránh Future trong build).
class AssetPackCache {
  static String? _rootPath;
  static Set<String> _paths = const {};

  static Future<void> refresh(Directory root) async {
    _rootPath = root.path;
    final found = <String>{};
    if (await root.exists()) {
      await for (final e in root.list(recursive: true)) {
        if (e is File && !e.path.endsWith('.part')) {
          found.add(p.relative(e.path, from: root.path).replaceAll('\\', '/'));
        }
      }
    }
    _paths = found;
  }

  /// File trên máy của [assetPath] nếu đã tải về, ngược lại null.
  static File? fileFor(String assetPath) {
    final root = _rootPath;
    if (root == null || !_paths.contains(assetPath)) return null;
    return File(p.join(root, assetPath));
  }

  /// Chỉ dùng trong test: đặt thư mục gốc + danh sách file sẵn.
  static void debugSet(String rootPath, Set<String> paths) {
    _rootPath = rootPath;
    _paths = paths;
  }

  static void debugClear() {
    _rootPath = null;
    _paths = const {};
  }
}
