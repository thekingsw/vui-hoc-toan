// Logic thuần cho gói asset tải về (phase event): đọc manifest gói
// asset, lập kế hoạch tải (file nào thiếu/lệch sha), tính tiến trình.
// Không đụng Flutter/IO để unit test được.

/// Một file trong gói asset.
class AssetFileEntry {
  const AssetFileEntry({
    required this.path,
    required this.sha256,
    required this.size,
  });

  /// Đường dẫn tương đối dạng asset path hiện tại, vd
  /// `assets/images/islands/lop3_on_tap_bo_sung.webp`.
  final String path;
  final String sha256;
  final int size;
}

/// Manifest gói asset (assets_manifest.json do
/// tools/build_asset_pack.py sinh, tải qua /sync/).
class AssetPackManifest {
  const AssetPackManifest({
    required this.version,
    required this.files,
    required this.totalSize,
  });

  /// Version gói, tăng dần theo nội dung.
  final int version;
  final List<AssetFileEntry> files;
  final int totalSize;
}

/// Đọc manifest gói asset từ JSON đã giải mã; null nếu cấu trúc lạ.
AssetPackManifest? parseAssetPackManifest(dynamic json) {
  if (json is! Map) return null;
  final m = Map<String, dynamic>.from(json);
  final vRaw = m['version'];
  final version = vRaw is num ? vRaw.toInt() : null;
  final filesRaw = m['files'];
  if (version == null || filesRaw is! List) return null;
  final files = <AssetFileEntry>[];
  for (final e in filesRaw) {
    if (e is! Map) continue;
    final em = Map<String, dynamic>.from(e);
    final path = em['path'] as String?;
    final sha = em['sha256'] as String?;
    final sizeRaw = em['size'];
    if (path == null || path.isEmpty || sha == null || sha.isEmpty) {
      continue;
    }
    files.add(AssetFileEntry(
      path: path,
      sha256: sha,
      size: sizeRaw is num ? sizeRaw.toInt() : 0,
    ));
  }
  if (files.isEmpty) return null;
  final totalRaw = m['total_size'];
  final total = totalRaw is num
      ? totalRaw.toInt()
      : files.fold<int>(0, (s, f) => s + f.size);
  return AssetPackManifest(version: version, files: files, totalSize: total);
}

/// Lập kế hoạch tải: file nào chưa có trên máy hoặc sha lệch so với
/// manifest thì cần tải lại. [localSha] là map đường dẫn -> sha256
/// của file đang có (file thiếu = không có khóa).
List<AssetFileEntry> planAssetDownloads(
  AssetPackManifest remote,
  Map<String, String> localSha,
) {
  return [
    for (final f in remote.files)
      if (localSha[f.path] != f.sha256) f,
  ];
}

/// Tiến trình tải theo dung lượng: đã tải [downloadedBytes] trên tổng
/// [totalBytes] cần tải → 0..1 (kẹp, tổng ≤ 0 coi như xong).
double assetDownloadProgress(int downloadedBytes, int totalBytes) {
  if (totalBytes <= 0) return 1;
  final p = downloadedBytes / totalBytes;
  return p < 0 ? 0 : (p > 1 ? 1 : p);
}

/// Gói asset trên máy có đủ dùng không: đã ghi nhận version > 0 và
/// mọi file trong [expectedPaths] đều có mặt ([presentPaths]).
/// Chưa có manifest local thì dùng [expectedPaths] rỗng → chỉ xét
/// version.
bool assetPackReady({
  required int localVersion,
  required Set<String> expectedPaths,
  required Set<String> presentPaths,
}) {
  if (localVersion <= 0) return false;
  return expectedPaths.every(presentPaths.contains);
}

/// Có cần hiện màn tải asset không: chưa có gói dùng được, hoặc gói
/// trên server mới hơn gói trên máy. Không biết version server
/// (mất mạng, [remoteVersion] null) thì không chặn nếu đã có gói cũ.
bool assetDownloadNeeded({
  required bool localReady,
  required int localVersion,
  required int? remoteVersion,
}) {
  if (!localReady) return true;
  if (remoteVersion != null && remoteVersion > localVersion) return true;
  return false;
}

/// Đường dẫn file asset trên điện thoại: ghép thư mục gốc gói asset
/// với đường dẫn tương đối trong manifest. Trả null nếu đường dẫn
/// không an toàn (rỗng, tuyệt đối, hoặc chứa `..`).
String? assetLocalPath(String packRoot, String relPath) {
  final rel = relPath.trim();
  if (rel.isEmpty || rel.startsWith('/') || rel.contains('..')) return null;
  final root = packRoot.endsWith('/') ? packRoot.substring(0, packRoot.length - 1) : packRoot;
  return '$root/$rel';
}

/// Định dạng dung lượng cho màn tải, vd «3,2 MB».
String formatAssetSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) {
    return '${(bytes / 1024).toStringAsFixed(0)} KB';
  }
  return '${(bytes / 1048576).toStringAsFixed(1).replaceAll('.', ',')} MB';
}
