import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';

import '../game/minigame/noel_logic.dart';
import 'content_store.dart';
import 'database_service.dart';
import 'event_sync_service.dart'
    show ensureStatsBackfill, syncEventsToServer;
import 'message_logic.dart';
import 'quest_logic.dart' show todayString;
import 'tip_logic.dart';
import 'validator.dart';

/// Đồng bộ nội dung bài học từ app Soạn bài trên máy 92 (qua Tailscale).
///
/// Cách hoạt động:
/// - App Soạn bài xuất bản `manifest.json` + file từng đảo tại
///   [contentBaseUrl]. Manifest gồm data_version, schema_version,
///   min_app_version và danh sách đảo kèm version + sha256.
/// - App tải manifest, đảo nào có version mới hơn bản trong SQLite
///   (bảng content_*) thì tải file về, kiểm tra sha256 + validator,
///   rồi thay nội dung đảo đó trong một giao dịch.
/// - Lần mở đầu chưa có mạng: DataLoader nạp bản dự phòng đảo 1 đóng
///   gói trong app. Mất mạng thì app chạy như thường (offline).

const String contentBaseUrl = 'http://100.121.202.107:8097/sync/';

/// Phiên bản cấu trúc dữ liệu cao nhất app này đọc được.
const int supportedSchemaVersion = 1;

class IslandDataEntry {
  const IslandDataEntry({
    required this.islandId,
    required this.file,
    required this.version,
    this.sha256 = '',
    this.grade = 5,
  });

  final String islandId;
  final String file;
  final int version;
  final String sha256;

  /// Lớp của đảo theo manifest (Đợt 4 bước 2); manifest cũ không
  /// có trường này → mặc định 5.
  final int grade;
}

class MessagesEntry {
  const MessagesEntry({required this.file, this.version = 0, this.sha256 = ''});

  final String file;
  final int version;
  final String sha256;
}

/// File cấu hình season mini game (Châu rơi Noel, tùy chọn —
/// bản cũ bỏ qua), cùng dạng với [MessagesEntry].
class SeasonEntry {
  const SeasonEntry({required this.file, this.version = 0, this.sha256 = ''});

  final String file;
  final int version;
  final String sha256;
}

/// Manifest gói asset (phase event, tùy chọn — bản cũ bỏ qua):
/// trỏ tới assets_manifest.json, cùng dạng với [MessagesEntry].
class AssetsEntry {
  const AssetsEntry({required this.file, this.version = 0, this.sha256 = ''});

  final String file;
  final int version;
  final String sha256;
}

/// File tip mỗi ngày (tùy chọn — bản cũ bỏ qua),
/// cùng dạng với [MessagesEntry].
class TipsEntry {
  const TipsEntry({required this.file, this.version = 0, this.sha256 = ''});

  final String file;
  final int version;
  final String sha256;
}

class DataManifest {
  const DataManifest({
    required this.version,
    required this.schemaVersion,
    required this.minAppVersion,
    required this.islands,
    this.messages,
    this.season,
    this.assets,
    this.tips,
  });

  /// Phiên bản chung của bộ dữ liệu (data_version, hiển thị cho phụ huynh).
  final int version;

  /// Phiên bản cấu trúc dữ liệu.
  final int schemaVersion;

  /// Phiên bản app tối thiểu đọc được bộ dữ liệu này (vd '1.4.0').
  final String minAppVersion;

  /// island_id -> thông tin file.
  final Map<String, IslandDataEntry> islands;

  /// File thư của ba (F3, tùy chọn — bản cũ bỏ qua).
  final MessagesEntry? messages;

  /// File cấu hình season mini game (tùy chọn — bản cũ bỏ qua).
  final SeasonEntry? season;

  /// Manifest gói asset (phase event, tùy chọn — bản cũ bỏ qua).
  final AssetsEntry? assets;

  /// File tip mỗi ngày (tùy chọn — bản cũ bỏ qua).
  final TipsEntry? tips;
}

/// Đọc manifest JSON (định dạng app Soạn bài); trả về null nếu cấu trúc lạ.
DataManifest? parseDataManifest(Map<String, dynamic> json) {
  final versionRaw = json['data_version'];
  final version = versionRaw is num ? versionRaw.toInt() : null;
  final islandsRaw = json['islands'];
  if (version == null || islandsRaw is! List) return null;
  final islands = <String, IslandDataEntry>{};
  for (final e in islandsRaw) {
    if (e is! Map) continue;
    final m = Map<String, dynamic>.from(e);
    final islandId = m['island_id'] as String?;
    final file = m['file'] as String?;
    final vRaw = m['version'];
    final v = vRaw is num ? vRaw.toInt() : null;
    if (islandId == null ||
        islandId.isEmpty ||
        file == null ||
        file.isEmpty ||
        v == null) {
      continue;
    }
    islands[islandId] = IslandDataEntry(
      islandId: islandId,
      file: file,
      version: v,
      sha256: m['sha256'] as String? ?? '',
      grade: m['grade'] is num ? (m['grade'] as num).toInt() : 5,
    );
  }
  final schemaRaw = json['schema_version'];
  MessagesEntry? messages;
  final msgRaw = json['messages'];
  if (msgRaw is Map) {
    final m = Map<String, dynamic>.from(msgRaw);
    final file = m['file'] as String?;
    if (file != null && file.isNotEmpty) {
      final vRaw = m['version'];
      messages = MessagesEntry(
        file: file,
        version: vRaw is num ? vRaw.toInt() : 0,
        sha256: m['sha256'] as String? ?? '',
      );
    }
  }
  SeasonEntry? season;
  final seasonRaw = json['season'];
  if (seasonRaw is Map) {
    final m = Map<String, dynamic>.from(seasonRaw);
    final file = m['file'] as String?;
    if (file != null && file.isNotEmpty) {
      final vRaw = m['version'];
      season = SeasonEntry(
        file: file,
        version: vRaw is num ? vRaw.toInt() : 0,
        sha256: m['sha256'] as String? ?? '',
      );
    }
  }
  AssetsEntry? assets;
  final assetsRaw = json['assets'];
  if (assetsRaw is Map) {
    final m = Map<String, dynamic>.from(assetsRaw);
    final file = m['file'] as String?;
    if (file != null && file.isNotEmpty) {
      final vRaw = m['version'];
      assets = AssetsEntry(
        file: file,
        version: vRaw is num ? vRaw.toInt() : 0,
        sha256: m['sha256'] as String? ?? '',
      );
    }
  }
  TipsEntry? tips;
  final tipsRaw = json['tips'];
  if (tipsRaw is Map) {
    final m = Map<String, dynamic>.from(tipsRaw);
    final file = m['file'] as String?;
    if (file != null && file.isNotEmpty) {
      final vRaw = m['version'];
      tips = TipsEntry(
        file: file,
        version: vRaw is num ? vRaw.toInt() : 0,
        sha256: m['sha256'] as String? ?? '',
      );
    }
  }
  return DataManifest(
    version: version,
    schemaVersion: schemaRaw is num ? schemaRaw.toInt() : 1,
    minAppVersion: json['min_app_version'] as String? ?? '',
    islands: islands,
    messages: messages,
    season: season,
    assets: assets,
    tips: tips,
  );
}

/// Tính danh sách đảo cần tải: đảo có phiên bản trên server lớn hơn
/// phiên bản đang có trong kho nội dung trên máy (chưa có = 0).
/// Khi truyền [grade] (Đợt 4 bước 2): chỉ xét đảo thuộc lớp đó —
/// đảo lớp khác không tải (đã có trong kho thì giữ nguyên, không xóa).
List<String> planDataUpdates(
  Map<String, int> localVersions,
  DataManifest remote, {
  int? grade,
}) {
  final result = <String>[];
  for (final e in remote.islands.entries) {
    if (grade != null && e.value.grade != grade) continue;
    final local = localVersions[e.key] ?? 0;
    if (e.value.version > local) result.add(e.key);
  }
  return result;
}

/// So sánh hai chuỗi phiên bản dạng '1.4.0'. Trả về số âm nếu a < b,
/// 0 nếu bằng, số dương nếu a > b. Phần không phải số tính là 0.
int compareVersions(String a, String b) {
  List<int> parts(String s) => s
      .split('.')
      .map((p) => int.tryParse(p.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
      .toList();
  final pa = parts(a);
  final pb = parts(b);
  final n = pa.length > pb.length ? pa.length : pb.length;
  for (var i = 0; i < n; i++) {
    final x = i < pa.length ? pa[i] : 0;
    final y = i < pb.length ? pb[i] : 0;
    if (x != y) return x - y;
  }
  return 0;
}

class DataUpdateResult {
  const DataUpdateResult({
    required this.updatedIslands,
    required this.errors,
    required this.currentVersion,
    this.newBottleMessages = 0,
  });

  /// Các đảo vừa tải bản mới thành công.
  final List<String> updatedIslands;

  /// Lỗi gặp phải (mạng, dữ liệu hỏng...) — rỗng = êm.
  final List<String> errors;

  /// Phiên bản dữ liệu hiện tại trên máy sau khi kiểm tra.
  final int currentVersion;

  /// Số thư mới vừa nhận trong lần kiểm tra này (F3).
  final int newBottleMessages;

  bool get hasUpdates => updatedIslands.isNotEmpty;
}

/// Phiên bản dữ liệu đang có trên máy (trong kho nội dung SQLite).
Future<int> currentDataVersion([ContentStore? store]) async {
  return (store ?? ContentStore()).dataVersion();
}

/// Kiểm tra và tải nội dung bài học mới từ máy 92. Mọi lỗi đều được ghi
/// vào [DataUpdateResult.errors] thay vì ném ra ngoài, để app chạy tiếp.
/// Nếu có [appDb] thì tải luôn thư của ba (F3) trong cùng lần kiểm tra.
/// Chỉ tải đảo thuộc lớp [grade] của hồ sơ đang chọn (Đợt 4 bước 2).
Future<DataUpdateResult> checkAndUpdateData(
    [ContentStore? store,
    AppDatabase? appDb,
    int grade = 5,
    String profileName = '']) async {
  final contentStore = store ?? ContentStore();
  final errors = <String>[];
  final updated = <String>[];
  var currentVersion = await contentStore.dataVersion();

  DataManifest? remote;
  try {
    final resp = await http
        .get(
          Uri.parse(
              '${contentBaseUrl}manifest.json?t=${DateTime.now().millisecondsSinceEpoch}'),
          headers: const {'User-Agent': 'toan-lop-5-app'},
        )
        .timeout(const Duration(seconds: 8));
    if (resp.statusCode != 200) {
      errors.add('Không tải được danh sách bài học (HTTP ${resp.statusCode}).');
      return DataUpdateResult(
          updatedIslands: updated,
          errors: errors,
          currentVersion: currentVersion);
    }
    final json = jsonDecode(utf8.decode(resp.bodyBytes));
    if (json is Map<String, dynamic>) remote = parseDataManifest(json);
    if (remote == null) {
      errors.add('Danh sách bài học trên máy chủ không đúng định dạng.');
      return DataUpdateResult(
          updatedIslands: updated,
          errors: errors,
          currentVersion: currentVersion);
    }
  } catch (_) {
    errors.add('Không có mạng hoặc máy chủ không phản hồi.');
    return DataUpdateResult(
        updatedIslands: updated,
        errors: errors,
        currentVersion: currentVersion);
  }

  if (remote.schemaVersion > supportedSchemaVersion) {
    errors.add('Bài học mới cần phiên bản app mới hơn.');
    return DataUpdateResult(
        updatedIslands: updated,
        errors: errors,
        currentVersion: currentVersion);
  }

  final info = await PackageInfo.fromPlatform();
  final appBuild = int.tryParse(info.buildNumber) ?? 0;
  if (remote.minAppVersion.isNotEmpty &&
      compareVersions(info.version, remote.minAppVersion) < 0) {
    errors.add('Bài học mới cần cập nhật app lên ${remote.minAppVersion}.');
    return DataUpdateResult(
        updatedIslands: updated,
        errors: errors,
        currentVersion: currentVersion);
  }

  final localVersions = await contentStore.islandVersions();
  final toUpdate = planDataUpdates(localVersions, remote, grade: grade);

  for (final islandId in toUpdate) {
    final entry = remote.islands[islandId]!;
    try {
      final resp = await http
          .get(Uri.parse('$contentBaseUrl${entry.file}'),
              headers: const {'User-Agent': 'toan-lop-5-app'})
          .timeout(const Duration(seconds: 20));
      if (resp.statusCode != 200) {
        errors.add('Đảo $islandId: tải lỗi HTTP ${resp.statusCode}.');
        continue;
      }
      if (entry.sha256.isNotEmpty &&
          sha256.convert(resp.bodyBytes).toString() != entry.sha256) {
        errors.add('Đảo $islandId: file tải về bị hỏng (sai mã kiểm tra).');
        continue;
      }
      final json = jsonDecode(utf8.decode(resp.bodyBytes));
      if (json is! Map<String, dynamic>) {
        errors.add('Đảo $islandId: file không đúng định dạng JSON.');
        continue;
      }
      if (json['island_id'] != islandId) {
        errors.add('Đảo $islandId: island_id trong file không khớp.');
        continue;
      }
      final validationErrors = validateIslandJson(json);
      if (validationErrors.isNotEmpty) {
        errors.add(
            'Đảo $islandId: dữ liệu chưa đạt kiểm tra (${validationErrors.first}).');
        continue;
      }
      await contentStore.replaceIsland(json, entry.version,
          appBuild: appBuild, grade: entry.grade);
      updated.add(islandId);
    } catch (_) {
      errors.add('Đảo $islandId: không tải được (mạng gián đoạn?).');
    }
  }

  if (updated.isNotEmpty) {
    currentVersion = remote.version;
    await contentStore.setDataVersion(remote.version);
  }

  var newBottles = 0;
  if (appDb != null && remote.messages != null) {
    newBottles = await _fetchBottleMessages(
        appDb, remote.messages!, errors,
        profileName: profileName);
  }
  if (appDb != null && remote.season != null) {
    await _fetchSeasonConfig(appDb, remote.season!, errors);
  }
  if (appDb != null && remote.tips != null) {
    await _fetchTips(appDb, remote.tips!, errors);
  }
  // Đẩy danh sách hồ sơ lên máy 92 để web Soạn bài hiện combobox
  // chọn người nhận thư đúng các bé đang có trên máy này.
  if (appDb != null) {
    await syncProfilesToServer(appDb);
    // Thống kê cũ chụp một lần mỗi hồ sơ rồi gửi cùng hàng đợi sự
    // kiện (trang Thống kê Soạn bài gộp theo mốc captured_at).
    await ensureStatsBackfill(appDb);
    await syncEventsToServer(appDb);
  }

  return DataUpdateResult(
    updatedIslands: updated,
    errors: errors,
    currentVersion: currentVersion,
    newBottleMessages: newBottles,
  );
}

/// Tải season.json, kiểm sha256 + định dạng, lưu nguyên JSON vào
/// settings để màn Sân chơi đọc khi mở. Lỗi mạng im lặng — app giữ
/// cấu hình cũ (chưa có thì ẩn thẻ trò mùa vụ).
Future<void> _fetchSeasonConfig(
    AppDatabase db, SeasonEntry entry, List<String> errors) async {
  try {
    final resp = await http
        .get(Uri.parse('$contentBaseUrl${entry.file}'),
            headers: const {'User-Agent': 'toan-lop-5-app'})
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return;
    if (entry.sha256.isNotEmpty &&
        sha256.convert(resp.bodyBytes).toString() != entry.sha256) {
      errors.add('Season mini game: file tải về bị hỏng (sai mã kiểm tra).');
      return;
    }
    final text = utf8.decode(resp.bodyBytes);
    final json = jsonDecode(text);
    if (parseSeasonConfig(json) == null) {
      errors.add('Season mini game: file không đúng định dạng.');
      return;
    }
    await db.saveSeasonJson(text);
  } catch (_) {
    // Mất mạng: giữ cấu hình cũ, không báo lỗi ồn.
  }
}

/// Tải tips.json, kiểm sha256 + định dạng, thay toàn bộ kho tip.
/// Lỗi mạng im lặng — app giữ kho tip cũ (chưa có thì không hiện
/// popup tip).
Future<void> _fetchTips(
    AppDatabase db, TipsEntry entry, List<String> errors) async {
  try {
    final resp = await http
        .get(Uri.parse('$contentBaseUrl${entry.file}'),
            headers: const {'User-Agent': 'toan-lop-5-app'})
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return;
    if (entry.sha256.isNotEmpty &&
        sha256.convert(resp.bodyBytes).toString() != entry.sha256) {
      errors.add('Tip mỗi ngày: file tải về bị hỏng (sai mã kiểm tra).');
      return;
    }
    final json = jsonDecode(utf8.decode(resp.bodyBytes));
    final parsed = parseTips(json);
    await db.saveTips(parsed);
  } catch (_) {
    // Mất mạng: giữ kho tip cũ, không báo lỗi ồn.
  }
}

/// Tải messages.json, kiểm sha256, phát thư mới (trần 3/ngày, không
/// phát lại thư cũ). Lỗi mạng im lặng — trả về số thư mới nhận.
Future<int> _fetchBottleMessages(
    AppDatabase db, MessagesEntry entry, List<String> errors,
    {required String profileName}) async {
  try {
    final resp = await http
        .get(Uri.parse('$contentBaseUrl${entry.file}'),
            headers: const {'User-Agent': 'toan-lop-5-app'})
        .timeout(const Duration(seconds: 15));
    if (resp.statusCode != 200) return 0;
    if (entry.sha256.isNotEmpty &&
        sha256.convert(resp.bodyBytes).toString() != entry.sha256) {
      errors.add('Thư của ba: file tải về bị hỏng (sai mã kiểm tra).');
      return 0;
    }
    final json = jsonDecode(utf8.decode(resp.bodyBytes));
    final parsed = parseMessages(json);
    if (parsed.isEmpty) return 0;
    final now = DateTime.now();
    final startOfDay = DateTime(now.year, now.month, now.day);
    final receivedToday = await db.bottlesReceivedBetween(
      startOfDay.millisecondsSinceEpoch,
      startOfDay.add(const Duration(days: 1)).millisecondsSinceEpoch,
    );
    final fresh = pickNewMessages(
      parsed: parsed,
      existingIds: await db.bottleIds(),
      receivedToday: receivedToday,
      today: todayString(now),
      profileName: profileName,
    );
    for (final m in fresh) {
      await db.insertBottleMessage(
          m.id, m.text, m.coins, now.millisecondsSinceEpoch);
    }
    return fresh.length;
  } catch (_) {
    return 0;
  }
}

/// Đẩy danh sách hồ sơ bé (tên + lớp + giới tính) lên máy 92 để
/// web Soạn bài hiện combobox chọn người nhận thư. Máy chủ thay
/// toàn bộ danh sách mỗi lần nhận. Lỗi mạng im lặng — lần mở app
/// hoặc lần kiểm tra dữ liệu kế tiếp sẽ đẩy lại.
Future<void> syncProfilesToServer(AppDatabase db) async {
  try {
    final profiles = await db.profiles();
    await http
        .post(
          Uri.parse('${contentBaseUrl}profiles'),
          headers: const {
            'User-Agent': 'toan-lop-5-app',
            'Content-Type': 'application/json',
          },
          body: jsonEncode({
            'profiles': [
              for (final p in profiles)
                {'name': p.name, 'grade': p.grade, 'gender': p.gender},
            ],
          }),
        )
        .timeout(const Duration(seconds: 8));
  } catch (_) {
    // Mất mạng: bỏ qua, không báo lỗi ồn.
  }
}
