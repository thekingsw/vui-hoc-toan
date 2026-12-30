import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import 'ceiling_logic.dart';
import 'profile_logic.dart';
import 'review_logic.dart';
import 'skill_logic.dart';
import 'tip_logic.dart';

/// Lưu trữ sqflite — bám bảng mục 7 của SPEC (bản đã sửa):
/// - progress(island_id, lesson_id, practice_done, last_played):
///   một dòng cho mỗi bài học.
/// - island_progress(island_id, best_stars, unlocked, unlocked_by_parent,
///   last_played): sao lưu theo đảo, không lưu trong progress.
/// - answer_log, review_box (giai đoạn 2 mới dùng review_box),
///   profile, settings.
///
/// PIN phụ huynh mặc định: 1234 (lưu dạng hash FNV-1a, chỉ là khóa
/// tối giản chống bé bấm nhầm, không phải bảo mật thật).
///
/// Đợt 4 (DB v17): mọi bảng tiến độ gắn `profile_id` (hồ sơ bé).
/// [activeProfileId] là hồ sơ đang chọn — mọi truy vấn tiến độ lọc
/// theo id này. Bảng nội dung (content_*) dùng chung, không gắn
/// profile_id (lọc theo lớp là bước sau). Cài đặt theo bé
/// (ước mơ, chủ đề bản đồ, bạn đồng hành) nằm ở `profile_settings`;
/// cài đặt toàn cục (âm thanh, rung, PIN...) vẫn ở `settings`.

class IslandProgress {
  IslandProgress({
    required this.islandId,
    this.bestStars = 0,
    this.unlocked = false,
    this.unlockedByParent = false,
  });

  final String islandId;
  final int bestStars;
  final bool unlocked;
  final bool unlockedByParent;
}

/// Hash FNV-1a 32-bit — đủ để đối chiếu PIN, không lưu PIN dạng thô.
String pinHash(String pin) {
  var hash = 0x811c9dc5;
  for (final code in pin.codeUnits) {
    hash ^= code;
    hash = (hash * 0x01000193) & 0xFFFFFFFF;
  }
  return hash.toRadixString(16).padLeft(8, '0');
}

const String defaultParentPin = '1234';

/// PIN mặc định của mỗi bé (anh chốt 30/12/2026): tránh các bé
/// vào hồ sơ của nhau, bé đổi được, phụ huynh reset về mặc định.
const String defaultChildPin = '1111';

/// PIN hợp lệ: đúng 4 chữ số.
bool isValidPin(String pin) => RegExp(r'^\d{4}$').hasMatch(pin);

/// Mọi bảng tiến độ gắn profile_id (Đợt 4). Dùng cho xóa hồ sơ.
const List<String> _profileDataTables = [
  'progress',
  'island_progress',
  'answer_log',
  'question_exposure',
  'review_box',
  'skill_stats',
  'skill_window',
  'owned_items',
  'reward_log',
  'daily_activity',
  'daily_quest',
  'streak_state',
  'bottle_messages',
  'badges',
  'badge_counters',
  'minigame_stats',
  'piggy_state',
  'island_build',
  'companions',
  'shop_seen',
  'tip_shown',
  'skill_ceiling',
  'last_practice_round',
];

class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  /// Chỉ dùng trong test: đường dẫn file DB thay cho getDatabasesPath.
  static String? testDatabasePath;

  Database? _db;

  /// Hồ sơ bé đang chọn — mọi truy vấn tiến độ lọc theo id này.
  /// Splash nạp từ settings.active_profile_id lúc mở app; đổi hồ sơ
  /// thì cập nhật cả ở đây lẫn provider + lưu lại vào settings.
  int activeProfileId = 1;

  Future<Database> get db async {
    final existing = _db;
    if (existing != null) return existing;
    final created = await _open();
    _db = created;
    return created;
  }

  Future<Database> _open() async {
    final path =
        testDatabasePath ?? p.join(await getDatabasesPath(), 'toan_lop_5.db');
    final database = await openDatabase(
      path,
      version: 33,
      onUpgrade: (db, oldVersion, newVersion) async {
        // v2: thêm cờ giảm hiệu ứng + đánh dấu đã xem bài Học.
        // Chỉ thêm cột, giữ nguyên tiến độ của bé.
        if (oldVersion < 2) {
          await db.execute(
              'ALTER TABLE settings ADD COLUMN reduce_effects INTEGER NOT NULL DEFAULT 0');
          await db.execute(
              'ALTER TABLE progress ADD COLUMN lesson_viewed INTEGER NOT NULL DEFAULT 0');
        }
        // v3: xu + cửa hàng (SPEC giao diện mục 8, 10).
        if (oldVersion < 3) {
          await db.execute('''
            CREATE TABLE owned_items(
              item_id TEXT PRIMARY KEY,
              equipped INTEGER NOT NULL DEFAULT 0,
              acquired_at INTEGER
            )''');
          await db.execute('''
            CREATE TABLE reward_log(
              key TEXT PRIMARY KEY,
              claimed_at INTEGER
            )''');
          await db.execute(
              'ALTER TABLE island_progress ADD COLUMN completed_at INTEGER');
        }
        // v4: bảng nội dung bài học đồng bộ từ app Soạn bài (máy 92).
        // Tách hẳn khỏi bảng tiến độ; chỉ thêm bảng mới.
        if (oldVersion < 4) {
          await _createContentTables(db);
        }
        // v5: hình minh họa (figure) cho thẻ học + câu hỏi hình học.
        if (oldVersion < 5) {
          await db
              .execute('ALTER TABLE content_cards ADD COLUMN figure_json TEXT');
          await db.execute(
              'ALTER TABLE content_questions ADD COLUMN figure_json TEXT');
        }
        // v6: Đợt A Học thông minh — tags câu hỏi, hộp ôn Leitner,
        // thống kê kỹ năng.
        if (oldVersion < 6) {
          await db.execute(
              'ALTER TABLE content_questions ADD COLUMN tags_json TEXT');
          await db.execute(
              'ALTER TABLE review_box ADD COLUMN box INTEGER NOT NULL DEFAULT 1');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS skill_stats(
              skill TEXT PRIMARY KEY,
              correct_count INTEGER NOT NULL DEFAULT 0,
              wrong_count INTEGER NOT NULL DEFAULT 0,
              last_at INTEGER
            )''');
        }
        // v7: Đợt C loại câu mới — dữ liệu phụ (pairs/items/bank/column)
        // gộp trong extra_json.
        if (oldVersion < 7) {
          await db.execute(
              'ALTER TABLE content_questions ADD COLUMN extra_json TEXT');
        }
        // v8: biểu thức calc để sinh câu biến thể khi ôn lại.
        if (oldVersion < 8) {
          await db
              .execute('ALTER TABLE content_questions ADD COLUMN calc TEXT');
        }
        // v9: F1 — công tắc nhạc nền + rung.
        if (oldVersion < 9) {
          await db.execute(
              'ALTER TABLE settings ADD COLUMN music_enabled INTEGER NOT NULL DEFAULT 1');
          await db.execute(
              'ALTER TABLE settings ADD COLUMN haptics_enabled INTEGER NOT NULL DEFAULT 1');
        }
        // v10: F2 — nhiệm vụ ngày + chuỗi ngày.
        if (oldVersion < 10) {
          await _createQuestTables(db);
        }
        // v11: F3 — chai thư từ ba.
        if (oldVersion < 11) {
          await _createBottleTable(db);
        }
        // v12: F4 — huy hiệu theo kỹ năng.
        if (oldVersion < 12) {
          await _createBadgeTables(db);
        }
        // v13: công tắc phụ huynh cho phép bỏ qua câu hỏi (xem trước
        // câu hỏi). F6 sau này thêm minigame_timer ở version kế tiếp.
        if (oldVersion < 13) {
          await db.execute(
              'ALTER TABLE settings ADD COLUMN allow_skip_question INTEGER NOT NULL DEFAULT 0');
        }
        // v14: F6 — công tắc tính giờ mini game + kỷ lục mini game.
        if (oldVersion < 14) {
          await db.execute(
              'ALTER TABLE settings ADD COLUMN minigame_timer INTEGER NOT NULL DEFAULT 0');
          await _createMinigameTable(db);
        }
        // v15: F7 mục 7C — ước mơ (món đang mơ) + ống heo + đảo của tớ.
        if (oldVersion < 15) {
          await db.execute('ALTER TABLE settings ADD COLUMN wish_item_id TEXT');
          await _createShop7cTables(db);
        }
        // v16: F7 mục 7C.4–7C.5 — chủ đề bản đồ đang dùng + bạn
        // đồng hành (cấp từng bạn + bạn đang đi theo).
        if (oldVersion < 16) {
          await db.execute('ALTER TABLE settings ADD COLUMN map_theme_id TEXT');
          await db.execute(
              'ALTER TABLE settings ADD COLUMN active_companion_id TEXT');
          await _createCompanionTable(db);
        }
        // v17: Đợt 4 — hồ sơ bé: bảng profiles + gắn profile_id vào
        // mọi bảng tiến độ. Dữ liệu cũ tự gán vào hồ sơ đầu tiên
        // (id 1, trùng dòng ví `profile` id=1 sẵn có) — không mất
        // tiến độ, không mất xu.
        if (oldVersion < 17) {
          await _migrateToProfiles(db);
        }
        // v18: Đợt 4 bước 2 — lớp của từng đảo nội dung (lọc nội
        // dung theo lớp của hồ sơ). Đảo đã tải từ trước mặc định
        // lớp 5. Kiểm tra cột trước khi thêm vì đường nâng cấp từ
        // < v4 đã tạo bảng kèm cột này qua _createContentTables.
        if (oldVersion < 18) {
          final cols = await db.rawQuery("PRAGMA table_info(content_islands)");
          final hasGrade = cols.any((c) => c['name'] == 'grade');
          if (!hasGrade) {
            await db.execute(
                'ALTER TABLE content_islands ADD COLUMN grade INTEGER NOT NULL DEFAULT 5');
          }
        }
        // v19: avatar hồ sơ — avatar đang dùng của từng bé nằm ở
        // profile_settings.avatar_id (null = mặc định theo giới
        // tính). Kiểm tra cột trước khi thêm vì đường nâng cấp từ
        // < v17 tạo profile_settings ở khối v17 (chưa có cột này);
        // DB thiếu hẳn bảng (schema rút gọn) thì tạo luôn kèm cột.
        if (oldVersion < 19) {
          final cols = await db.rawQuery("PRAGMA table_info(profile_settings)");
          if (cols.isEmpty) {
            await db.execute('''
              CREATE TABLE IF NOT EXISTS profile_settings(
                profile_id INTEGER PRIMARY KEY,
                wish_item_id TEXT,
                map_theme_id TEXT,
                active_companion_id TEXT,
                avatar_id TEXT
              )''');
          } else if (!cols.any((c) => c['name'] == 'avatar_id')) {
            await db.execute(
                'ALTER TABLE profile_settings ADD COLUMN avatar_id TEXT');
          }
        }
        // v20: streak rương mốc — tháng của chuỗi (reset theo
        // tháng) + số ngày nghỉ liên tiếp đã tính (lùi mốc mỗi
        // 3 ngày nghỉ). Kiểm tra cột trước khi thêm vì đường
        // nâng cấp từ < v17 tạo streak_state qua _v17Bodies
        // (đã kèm 2 cột này).
        if (oldVersion < 20) {
          final cols = await db.rawQuery("PRAGMA table_info(streak_state)");
          if (cols.isNotEmpty) {
            if (!cols.any((c) => c['name'] == 'month')) {
              await db
                  .execute('ALTER TABLE streak_state ADD COLUMN month TEXT');
            }
            if (!cols.any((c) => c['name'] == 'missed_days')) {
              await db.execute(
                  'ALTER TABLE streak_state ADD COLUMN missed_days INTEGER NOT NULL DEFAULT 0');
            }
          }
        }
        // v21: cấu hình season mini game (Châu rơi Noel) tải từ
        // Soạn bài, lưu nguyên JSON trong settings.
        if (oldVersion < 21) {
          final cols = await db.rawQuery("PRAGMA table_info(settings)");
          if (cols.isNotEmpty && !cols.any((c) => c['name'] == 'season_json')) {
            await db
                .execute('ALTER TABLE settings ADD COLUMN season_json TEXT');
          }
        }
        // v22: phase event — version gói asset đã tải về máy
        // (0 = chưa tải lần nào, app hiện màn tải asset).
        if (oldVersion < 22) {
          final cols = await db.rawQuery("PRAGMA table_info(settings)");
          if (cols.isNotEmpty &&
              !cols.any((c) => c['name'] == 'asset_pack_version')) {
            await db.execute(
                'ALTER TABLE settings ADD COLUMN asset_pack_version INTEGER NOT NULL DEFAULT 0');
          }
        }
        // v23: cân bằng Châu rơi Noel — chuỗi ván đạt ≥ 5 xu +
        // bậc khó tăng dần theo hồ sơ, lưu cùng dòng kỷ lục của
        // trò trong minigame_stats. Kiểm tra cột trước khi thêm vì
        // đường nâng cấp từ < v17 tạo bảng qua _v17Bodies (đã kèm
        // 2 cột này).
        if (oldVersion < 23) {
          final cols = await db.rawQuery("PRAGMA table_info(minigame_stats)");
          if (cols.isNotEmpty) {
            if (!cols.any((c) => c['name'] == 'win_streak')) {
              await db.execute(
                  'ALTER TABLE minigame_stats ADD COLUMN win_streak INTEGER NOT NULL DEFAULT 0');
            }
            if (!cols.any((c) => c['name'] == 'difficulty_level')) {
              await db.execute(
                  'ALTER TABLE minigame_stats ADD COLUMN difficulty_level INTEGER NOT NULL DEFAULT 0');
            }
          }
        }
        // v24: cơ chế chuỗi ngày mới (2026-12-05) — số chu kỳ
        // chuỗi (đạt mốc 30 nhận thưởng xong thì chu kỳ +1, bắt
        // đầu lại từ 0). Dữ liệu cũ giữ nguyên current/best, chu
        // kỳ bắt đầu 0. Kiểm tra cột trước khi thêm vì đường nâng
        // cấp từ < v17 tạo streak_state qua _v17Bodies (đã kèm
        // cột này).
        if (oldVersion < 24) {
          final cols = await db.rawQuery("PRAGMA table_info(streak_state)");
          if (cols.isNotEmpty && !cols.any((c) => c['name'] == 'cycle')) {
            await db.execute(
                'ALTER TABLE streak_state ADD COLUMN cycle INTEGER NOT NULL DEFAULT 0');
          }
        }
        // v25: dấu «mới» ở cửa hàng — tập vật phẩm bé đã xem qua
        // (vào cửa hàng là đánh dấu đã xem toàn bộ danh mục lúc
        // đó; đợt cập nhật sau có món mới thì hiện chấm đỏ).
        if (oldVersion < 25) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS shop_seen(
              profile_id INTEGER NOT NULL,
              item_id TEXT NOT NULL,
              PRIMARY KEY(profile_id, item_id)
            )''');
        }
        // v26: "Tip of the day" — kho tip đã sync từ máy 92 (bảng
        // tips, chung cho mọi hồ sơ, thay toàn bộ mỗi lần sync)
        // + lần hiện gần nhất theo hồ sơ (tip_shown, để không lặp
        // tip đã hiện trong 7 ngày).
        if (oldVersion < 26) {
          await db.execute('''
            CREATE TABLE IF NOT EXISTS tips(
              tip_id TEXT PRIMARY KEY,
              grade INTEGER NOT NULL,
              skill TEXT NOT NULL,
              title TEXT NOT NULL,
              body TEXT NOT NULL,
              figure_json TEXT
            )''');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS tip_shown(
              profile_id INTEGER NOT NULL,
              tip_id TEXT NOT NULL,
              shown_at INTEGER NOT NULL,
              PRIMARY KEY(profile_id, tip_id)
            )''');
        }
        // v27: thời gian chờ đóng popup Tip do phụ huynh cấu hình
        // trong Góc phụ huynh (-1 tự động, 0 không chờ, >0 cố định
        // số giây cho cả popup).
        if (oldVersion < 27) {
          final cols = await db.rawQuery("PRAGMA table_info(settings)");
          if (cols.isNotEmpty &&
              !cols.any((c) => c['name'] == 'tip_read_seconds')) {
            await db.execute(
                'ALTER TABLE settings ADD COLUMN tip_read_seconds INTEGER NOT NULL DEFAULT -1');
          }
        }
        // v28: Mũ tuần lộc (hat_reindeer) chuyển thành bộ nguyên
        // con Cáo tuần lộc (outfit_reindeer) — anh chê mũ riêng
        // xấu, không ăn nhập (08/12/2026). Hồ sơ đã mua mũ thì
        // tự sở hữu bộ, mũ đang đội thì gỡ (xóa hẳn dòng mũ).
        if (oldVersion < 28) {
          final cols = await db.rawQuery("PRAGMA table_info(owned_items)");
          if (cols.any((c) => c['name'] == 'profile_id')) {
            await db.execute('''
              INSERT OR IGNORE INTO owned_items
                (profile_id, item_id, equipped, acquired_at)
              SELECT profile_id, 'outfit_reindeer', 0, acquired_at
              FROM owned_items WHERE item_id = 'hat_reindeer'
            ''');
            await db.execute(
                "DELETE FROM owned_items WHERE item_id = 'hat_reindeer'");
          }
        }
        // v29: tip gắn thứ tự đảo đã hoàn thành (anh chốt
        // 09/12/2026). Tip cũ chưa có thứ tự đảo thì 99 = ẩn,
        // sync tips.json mới sẽ ghi lại đúng thứ tự.
        if (oldVersion < 29) {
          final cols = await db.rawQuery("PRAGMA table_info(tips)");
          if (cols.isNotEmpty &&
              !cols.any((c) => c['name'] == 'island_order')) {
            await db.execute(
                'ALTER TABLE tips ADD COLUMN island_order INTEGER NOT NULL DEFAULT 99');
          }
        }
        // v30: GĐ2 đợt mới (13/12/2026) — trần kỹ năng theo bé +
        // hàng đợi sự kiện thống kê chờ đồng bộ Soạn bài + câu của
        // lượt luyện gần nhất theo bài (chống lặp thuộc đề).
        if (oldVersion < 30) {
          await _createStatsTables(db);
        }
        // v33: Đảo Kho Báu thật — kim cương, đợt thi đã nộp
        // (khóa 1 lần/đợt/hồ sơ), vật phẩm cửa hàng đảo.
        if (oldVersion < 33) {
          await _createTreasureTables(db);
        }
        // v32: PIN riêng từng bé (anh chốt 30/12/2026). Cột
        // pin_hash null = PIN mặc định 1111, không mất dữ liệu.
        if (oldVersion < 32) {
          final cols = await db.rawQuery('PRAGMA table_info(profiles)');
          if (cols.isNotEmpty &&
              !cols.any((c) => c['name'] == 'pin_hash')) {
            await db.execute(
                'ALTER TABLE profiles ADD COLUMN pin_hash TEXT');
          }
        }
        if (oldVersion < 31) {
          await _createQuestionExposureTable(db);
          final answerColumns = await db.rawQuery('PRAGMA table_info(answer_log)');
          if (answerColumns.isNotEmpty) {
            await db.execute('ALTER TABLE answer_log ADD COLUMN reserve_id TEXT');
            await db.execute('''
              INSERT INTO question_exposure(profile_id, kind, question_id, seen_count)
              SELECT profile_id, 'boss', question_id, COUNT(*)
              FROM answer_log WHERE mode = 'quiz'
              GROUP BY profile_id, question_id
            ''');
          }
        }
      },
      onCreate: (db, version) async {
        await _createV17Tables(db);
        await db.execute('ALTER TABLE profiles ADD COLUMN pin_hash TEXT');
        await _createTreasureTables(db);
        await _createContentTables(db);
        await _createQuestionExposureTable(db);
        await db.execute('ALTER TABLE answer_log ADD COLUMN reserve_id TEXT');
        await db.insert('settings', {
          'id': 1,
          'sound_on': 1,
          'reduce_effects': 0,
          'music_enabled': 1,
          'haptics_enabled': 1,
          'allow_skip_question': 0,
          'minigame_timer': 0,
          'wish_item_id': null,
          'map_theme_id': null,
          'active_companion_id': null,
          'daily_limit_minutes': null,
          'parent_pin_hash': pinHash(defaultParentPin),
          'active_profile_id': 1,
        });
        // Chưa tạo hồ sơ ở đây: cài mới thì màn tạo hồ sơ lần đầu
        // sẽ tạo hồ sơ + ví xu + mở đảo 1 cho bé đó.
      },
    );
    return database;
  }

  // --- Schema v17 (Đợt 4) ---

  /// SQL tạo một bảng tiến độ v17. [name] cho phép tạo bản tạm
  /// `new_<bảng>` khi migration.
  static String _v17TableSql(String name, String body) =>
      'CREATE TABLE $name($body)';

  static const Map<String, String> _v17Bodies = {
    'progress': '''
      profile_id INTEGER NOT NULL,
      island_id TEXT NOT NULL,
      lesson_id TEXT NOT NULL,
      practice_done INTEGER NOT NULL DEFAULT 0,
      lesson_viewed INTEGER NOT NULL DEFAULT 0,
      last_played INTEGER,
      PRIMARY KEY (profile_id, island_id, lesson_id)''',
    'island_progress': '''
      profile_id INTEGER NOT NULL,
      island_id TEXT NOT NULL,
      best_stars INTEGER NOT NULL DEFAULT 0,
      unlocked INTEGER NOT NULL DEFAULT 0,
      unlocked_by_parent INTEGER NOT NULL DEFAULT 0,
      last_played INTEGER,
      completed_at INTEGER,
      PRIMARY KEY (profile_id, island_id)''',
    'answer_log': '''
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      profile_id INTEGER NOT NULL DEFAULT 1,
      question_id TEXT NOT NULL,
      correct INTEGER NOT NULL,
      answered_at INTEGER NOT NULL,
      mode TEXT NOT NULL''',
    'review_box': '''
      profile_id INTEGER NOT NULL,
      question_id TEXT NOT NULL,
      wrong_count INTEGER NOT NULL DEFAULT 0,
      next_review_at INTEGER,
      box INTEGER NOT NULL DEFAULT 1,
      PRIMARY KEY (profile_id, question_id)''',
    'skill_stats': '''
      profile_id INTEGER NOT NULL,
      skill TEXT NOT NULL,
      correct_count INTEGER NOT NULL DEFAULT 0,
      wrong_count INTEGER NOT NULL DEFAULT 0,
      last_at INTEGER,
      PRIMARY KEY (profile_id, skill)''',
    'skill_window': '''
      profile_id INTEGER NOT NULL DEFAULT 1,
      skill TEXT NOT NULL,
      at INTEGER NOT NULL,
      ok INTEGER NOT NULL''',
    'owned_items': '''
      profile_id INTEGER NOT NULL,
      item_id TEXT NOT NULL,
      equipped INTEGER NOT NULL DEFAULT 0,
      acquired_at INTEGER,
      PRIMARY KEY (profile_id, item_id)''',
    'reward_log': '''
      profile_id INTEGER NOT NULL,
      key TEXT NOT NULL,
      claimed_at INTEGER,
      PRIMARY KEY (profile_id, key)''',
    'daily_activity': '''
      profile_id INTEGER NOT NULL,
      date TEXT NOT NULL,
      answers INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (profile_id, date)''',
    'daily_quest': '''
      profile_id INTEGER NOT NULL,
      date TEXT NOT NULL,
      quest_id TEXT NOT NULL,
      target INTEGER NOT NULL,
      progress INTEGER NOT NULL DEFAULT 0,
      extra TEXT,
      claimed INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY(profile_id, date, quest_id)''',
    'streak_state': '''
      profile_id INTEGER PRIMARY KEY,
      current INTEGER NOT NULL DEFAULT 0,
      best INTEGER NOT NULL DEFAULT 0,
      last_active TEXT,
      shields INTEGER NOT NULL DEFAULT 0,
      run_start TEXT,
      month TEXT,
      missed_days INTEGER NOT NULL DEFAULT 0,
      cycle INTEGER NOT NULL DEFAULT 0''',
    'bottle_messages': '''
      profile_id INTEGER NOT NULL,
      id TEXT NOT NULL,
      text TEXT NOT NULL,
      coins INTEGER NOT NULL DEFAULT 0,
      received_at INTEGER NOT NULL,
      opened_at INTEGER,
      claimed INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (profile_id, id)''',
    'badges': '''
      profile_id INTEGER NOT NULL,
      badge_id TEXT NOT NULL,
      earned_at INTEGER NOT NULL,
      seen INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (profile_id, badge_id)''',
    'badge_counters': '''
      profile_id INTEGER NOT NULL,
      key TEXT NOT NULL,
      value INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (profile_id, key)''',
    'minigame_stats': '''
      profile_id INTEGER NOT NULL,
      game_id TEXT NOT NULL,
      plays INTEGER NOT NULL DEFAULT 0,
      best_score INTEGER NOT NULL DEFAULT 0,
      last_played TEXT,
      win_streak INTEGER NOT NULL DEFAULT 0,
      difficulty_level INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (profile_id, game_id)''',
    'piggy_state': '''
      profile_id INTEGER PRIMARY KEY,
      balance INTEGER NOT NULL DEFAULT 0,
      last_interest_week TEXT''',
    'island_build': '''
      profile_id INTEGER NOT NULL,
      building_id TEXT NOT NULL,
      level INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (profile_id, building_id)''',
    'companions': '''
      profile_id INTEGER NOT NULL,
      companion_id TEXT NOT NULL,
      level INTEGER NOT NULL DEFAULT 0,
      PRIMARY KEY (profile_id, companion_id)''',
  };

  /// Cột cũ (trước v17) của từng bảng — dùng khi chép dữ liệu cũ
  /// sang bảng mới trong migration.
  static const Map<String, String> _v16Columns = {
    'progress':
        'island_id, lesson_id, practice_done, lesson_viewed, last_played',
    'island_progress':
        'island_id, best_stars, unlocked, unlocked_by_parent, last_played, completed_at',
    'review_box': 'question_id, wrong_count, next_review_at, box',
    'skill_stats': 'skill, correct_count, wrong_count, last_at',
    'owned_items': 'item_id, equipped, acquired_at',
    'reward_log': 'key, claimed_at',
    'daily_activity': 'date, answers',
    'daily_quest': 'date, quest_id, target, progress, extra, claimed',
    'bottle_messages': 'id, text, coins, received_at, opened_at, claimed',
    'badges': 'badge_id, earned_at, seen',
    'badge_counters': 'key, value',
    'minigame_stats': 'game_id, plays, best_score, last_played',
    'island_build': 'building_id, level',
    'companions': 'companion_id, level',
  };

  /// Bảng GĐ2 đợt mới (DB v30): trần kỹ năng, hàng đợi sự kiện
  /// thống kê, câu lượt luyện gần nhất. Dùng chung cho cài mới và
  /// nâng cấp.
  static Future<void> _createQuestionExposureTable(Database db) => db.execute('''
    CREATE TABLE question_exposure(
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      profile_id INTEGER NOT NULL,
      kind TEXT NOT NULL,
      question_id TEXT NOT NULL,
      seen_count INTEGER NOT NULL,
      UNIQUE (profile_id, kind, question_id)
    )
  ''');

  static Future<void> _createStatsTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS skill_ceiling(
        profile_id INTEGER NOT NULL,
        skill TEXT NOT NULL,
        ceiling INTEGER NOT NULL DEFAULT 3,
        acc_correct INTEGER NOT NULL DEFAULT 0,
        acc_total INTEGER NOT NULL DEFAULT 0,
        updated_at INTEGER,
        PRIMARY KEY(profile_id, skill)
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS event_queue(
        event_id TEXT PRIMARY KEY,
        profile_id INTEGER NOT NULL,
        payload_json TEXT NOT NULL,
        created_at INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS last_practice_round(
        profile_id INTEGER NOT NULL,
        lesson_id TEXT NOT NULL,
        question_ids_json TEXT NOT NULL,
        PRIMARY KEY(profile_id, lesson_id)
      )''');
  }

  /// Tạo toàn bộ bảng v17 cho DB cài mới.
  static Future<void> _createV17Tables(Database db) async {
    await db.execute('''
      CREATE TABLE profiles(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        grade INTEGER NOT NULL DEFAULT 5,
        gender TEXT NOT NULL DEFAULT 'boy',
        mascot TEXT,
        created_at INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE profile_settings(
        profile_id INTEGER PRIMARY KEY,
        wish_item_id TEXT,
        map_theme_id TEXT,
        active_companion_id TEXT,
        avatar_id TEXT
      )''');
    await db.execute('''
      CREATE TABLE shop_seen(
        profile_id INTEGER NOT NULL,
        item_id TEXT NOT NULL,
        PRIMARY KEY(profile_id, item_id)
      )''');
    await db.execute('''
      CREATE TABLE tips(
        tip_id TEXT PRIMARY KEY,
        grade INTEGER NOT NULL,
        skill TEXT NOT NULL,
        title TEXT NOT NULL,
        body TEXT NOT NULL,
        island_order INTEGER NOT NULL DEFAULT 99,
        figure_json TEXT
      )''');
    await db.execute('''
      CREATE TABLE tip_shown(
        profile_id INTEGER NOT NULL,
        tip_id TEXT NOT NULL,
        shown_at INTEGER NOT NULL,
        PRIMARY KEY(profile_id, tip_id)
      )''');
    // Ví xu theo bé: id = profile_id.
    await db.execute('''
      CREATE TABLE profile(
        id INTEGER PRIMARY KEY,
        name TEXT,
        coins INTEGER NOT NULL DEFAULT 0,
        xp INTEGER NOT NULL DEFAULT 0,
        streak_days INTEGER NOT NULL DEFAULT 0,
        last_active_date TEXT,
        mascot_skin TEXT,
        unlocked_items TEXT
      )''');
    await db.execute('''
      CREATE TABLE settings(
        id INTEGER PRIMARY KEY,
        sound_on INTEGER NOT NULL DEFAULT 1,
        reduce_effects INTEGER NOT NULL DEFAULT 0,
        music_enabled INTEGER NOT NULL DEFAULT 1,
        haptics_enabled INTEGER NOT NULL DEFAULT 1,
        allow_skip_question INTEGER NOT NULL DEFAULT 0,
        minigame_timer INTEGER NOT NULL DEFAULT 0,
        wish_item_id TEXT,
        map_theme_id TEXT,
        active_companion_id TEXT,
        daily_limit_minutes INTEGER,
        parent_pin_hash TEXT NOT NULL,
        active_profile_id INTEGER NOT NULL DEFAULT 1,
        season_json TEXT,
        asset_pack_version INTEGER NOT NULL DEFAULT 0,
        tip_read_seconds INTEGER NOT NULL DEFAULT -1
      )''');
    for (final e in _v17Bodies.entries) {
      await db.execute(_v17TableSql(e.key, e.value));
    }
    await _createStatsTables(db);
  }

  /// Migration v16 → v17: tạo hồ sơ đầu tiên + gắn profile_id=1 cho
  /// toàn bộ dữ liệu cũ. Chạy trong onUpgrade (sqflite tự bọc
  /// transaction) nên lỗi giữa chừng không làm hỏng DB cũ.
  static Future<void> _migrateToProfiles(Database db) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await db.execute('''
      CREATE TABLE IF NOT EXISTS profiles(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT NOT NULL,
        grade INTEGER NOT NULL DEFAULT 5,
        gender TEXT NOT NULL DEFAULT 'boy',
        mascot TEXT,
        created_at INTEGER NOT NULL
      )''');
    // Hồ sơ đầu tiên nhận id 1 — trùng dòng ví `profile` id=1 sẵn có
    // nên xu cũ giữ nguyên.
    await db.rawInsert(
      'INSERT INTO profiles(id, name, grade, gender, mascot, created_at) '
      'VALUES(1, ?, ?, ?, NULL, ?)',
      [defaultProfileName, defaultProfileGrade, defaultProfileGender, now],
    );
    await db.execute(
        'ALTER TABLE settings ADD COLUMN active_profile_id INTEGER NOT NULL DEFAULT 1');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS profile_settings(
        profile_id INTEGER PRIMARY KEY,
        wish_item_id TEXT,
        map_theme_id TEXT,
        active_companion_id TEXT
      )''');
    // Cài đặt theo bé cũ nằm trong settings id=1 → chuyển sang
    // profile_settings của hồ sơ 1.
    await db.execute(
      'INSERT INTO profile_settings(profile_id, wish_item_id, map_theme_id, active_companion_id) '
      'SELECT 1, wish_item_id, map_theme_id, active_companion_id '
      'FROM settings WHERE id = 1',
    );
    // Bảng chỉ thêm cột (khóa chính không đổi).
    await db.execute(
        'ALTER TABLE answer_log ADD COLUMN profile_id INTEGER NOT NULL DEFAULT 1');
    await db.execute(
        'ALTER TABLE skill_window ADD COLUMN profile_id INTEGER NOT NULL DEFAULT 1');
    // Bảng đổi khóa chính: tạo bảng mới, chép dữ liệu với
    // profile_id=1, bỏ bảng cũ, đổi tên.
    for (final e in _v16Columns.entries) {
      final table = e.key;
      final columns = e.value;
      await db.execute(_v17TableSql('new_$table', _v17Bodies[table]!));
      await db.execute(
        'INSERT INTO new_$table(profile_id, $columns) '
        'SELECT 1, $columns FROM $table',
      );
      await db.execute('DROP TABLE $table');
      await db.execute('ALTER TABLE new_$table RENAME TO $table');
    }
    // streak_state / piggy_state cũ dùng id=1 làm khóa.
    await db
        .execute(_v17TableSql('new_streak_state', _v17Bodies['streak_state']!));
    await db.execute(
      'INSERT INTO new_streak_state(profile_id, current, best, last_active, shields, run_start) '
      'SELECT 1, current, best, last_active, shields, run_start '
      'FROM streak_state WHERE id = 1',
    );
    await db.execute('DROP TABLE streak_state');
    await db.execute('ALTER TABLE new_streak_state RENAME TO streak_state');
    await db
        .rawInsert('INSERT OR IGNORE INTO streak_state(profile_id) VALUES(1)');
    await db
        .execute(_v17TableSql('new_piggy_state', _v17Bodies['piggy_state']!));
    await db.execute(
      'INSERT INTO new_piggy_state(profile_id, balance, last_interest_week) '
      'SELECT 1, balance, last_interest_week FROM piggy_state WHERE id = 1',
    );
    await db.execute('DROP TABLE piggy_state');
    await db.execute('ALTER TABLE new_piggy_state RENAME TO piggy_state');
    await db
        .rawInsert('INSERT OR IGNORE INTO piggy_state(profile_id) VALUES(1)');
  }

  /// Bảng F7 mục 7C (v15): ống heo + cấp công trình đảo của tớ.
  static Future<void> _createShop7cTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS piggy_state(
        id INTEGER PRIMARY KEY CHECK(id = 1),
        balance INTEGER NOT NULL DEFAULT 0,
        last_interest_week TEXT
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS island_build(
        building_id TEXT PRIMARY KEY,
        level INTEGER NOT NULL DEFAULT 0
      )''');
    await db.rawInsert('INSERT OR IGNORE INTO piggy_state(id) VALUES(1)');
  }

  /// Bảng bạn đồng hành (v16, F7 mục 7C.5): cấp từng bạn.
  static Future<void> _createCompanionTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS companions(
        companion_id TEXT PRIMARY KEY,
        level INTEGER NOT NULL DEFAULT 0
      )''');
  }

  /// Bảng kỷ lục mini game (v14, F6).
  static Future<void> _createMinigameTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS minigame_stats(
        game_id TEXT PRIMARY KEY,
        plays INTEGER NOT NULL DEFAULT 0,
        best_score INTEGER NOT NULL DEFAULT 0,
        last_played TEXT
      )''');
  }

  /// Bảng huy hiệu (v12, F4).
  static Future<void> _createBadgeTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS skill_window(
        skill TEXT NOT NULL,
        at INTEGER NOT NULL,
        ok INTEGER NOT NULL
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS badges(
        badge_id TEXT PRIMARY KEY,
        earned_at INTEGER NOT NULL,
        seen INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS badge_counters(
        key TEXT PRIMARY KEY,
        value INTEGER NOT NULL DEFAULT 0
      )''');
  }

  /// Bảng chai thư (v11, F3). Không bị xóa khi resetProgress.
  static Future<void> _createBottleTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS bottle_messages(
        id TEXT PRIMARY KEY,
        text TEXT NOT NULL,
        coins INTEGER NOT NULL DEFAULT 0,
        received_at INTEGER NOT NULL,
        opened_at INTEGER,
        claimed INTEGER NOT NULL DEFAULT 0
      )''');
  }

  /// Bảng nhiệm vụ ngày + chuỗi ngày (v10, F2).
  static Future<void> _createQuestTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_activity(
        date TEXT PRIMARY KEY,
        answers INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS daily_quest(
        date TEXT NOT NULL,
        quest_id TEXT NOT NULL,
        target INTEGER NOT NULL,
        progress INTEGER NOT NULL DEFAULT 0,
        extra TEXT,
        claimed INTEGER NOT NULL DEFAULT 0,
        PRIMARY KEY(date, quest_id)
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS streak_state(
        id INTEGER PRIMARY KEY CHECK(id = 1),
        current INTEGER NOT NULL DEFAULT 0,
        best INTEGER NOT NULL DEFAULT 0,
        last_active TEXT,
        shields INTEGER NOT NULL DEFAULT 0,
        run_start TEXT
      )''');
    await db.rawInsert('INSERT OR IGNORE INTO streak_state(id) VALUES(1)');
  }

  /// Bảng nội dung (v4): đảo/bài/thẻ/câu đồng bộ từ app Soạn bài.
  static Future<void> _createContentTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS content_islands(
        island_id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        ord INTEGER NOT NULL DEFAULT 0,
        version INTEGER NOT NULL DEFAULT 0,
        grade INTEGER NOT NULL DEFAULT 5
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS content_lessons(
        lesson_id TEXT PRIMARY KEY,
        island_id TEXT NOT NULL,
        kind TEXT NOT NULL DEFAULT 'lesson',
        title TEXT NOT NULL,
        ord INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS content_cards(
        id TEXT PRIMARY KEY,
        lesson_id TEXT NOT NULL,
        ord INTEGER NOT NULL DEFAULT 0,
        heading TEXT NOT NULL DEFAULT '',
        body TEXT NOT NULL DEFAULT '',
        example TEXT,
        figure_json TEXT
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS content_questions(
        id TEXT PRIMARY KEY,
        lesson_id TEXT NOT NULL,
        type TEXT NOT NULL,
        difficulty INTEGER NOT NULL DEFAULT 1,
        prompt TEXT NOT NULL DEFAULT '',
        options_json TEXT NOT NULL DEFAULT '[]',
        answer TEXT NOT NULL DEFAULT '',
        hint TEXT DEFAULT '',
        explanation TEXT DEFAULT '',
        unit TEXT,
        min_app_version INTEGER NOT NULL DEFAULT 0,
        figure_json TEXT,
        tags_json TEXT,
        extra_json TEXT,
        calc TEXT
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS content_meta(
        key TEXT PRIMARY KEY,
        value TEXT
      )''');
  }

  // --- Hồ sơ bé (Đợt 4) ---

  /// Mọi hồ sơ, theo thứ tự tạo.
  Future<List<ChildProfile>> profiles() async {
    final d = await db;
    final rows = await d.query('profiles', orderBy: 'created_at ASC, id ASC');
    return rows.map(ChildProfile.fromMap).toList();
  }

  Future<ChildProfile?> profileById(int id) async {
    final d = await db;
    final rows =
        await d.query('profiles', where: 'id = ?', whereArgs: [id], limit: 1);
    return rows.isEmpty ? null : ChildProfile.fromMap(rows.first);
  }

  /// Lớp của hồ sơ đang chọn (profiles.grade theo [activeProfileId]).
  /// Chưa có hồ sơ / giá trị lạ → lớp 5 (mặc định dữ liệu hiện có).
  Future<int> activeProfileGrade() async {
    final d = await db;
    try {
      final rows = await d.query('profiles',
          columns: ['grade'],
          where: 'id = ?',
          whereArgs: [activeProfileId],
          limit: 1);
      if (rows.isEmpty) return defaultProfileGrade;
      return normalizeGrade(rows.first['grade'] as int?);
    } catch (_) {
      return defaultProfileGrade;
    }
  }

  /// Tạo hồ sơ mới kèm ví xu trống, cài đặt theo bé, ống heo,
  /// chuỗi ngày và đảo đầu tiên đã mở. Trả về id hồ sơ mới.
  Future<int> createProfile({
    required String name,
    required int grade,
    required String gender,
    String? mascot,
  }) async {
    final d = await db;
    final cleanName = sanitizeProfileName(name);
    return d.transaction((txn) async {
      final id = await txn.insert('profiles', {
        'name': cleanName,
        'grade': normalizeGrade(grade),
        'gender': normalizeGender(gender),
        'mascot': mascot,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      await txn.insert('profile', {'id': id, 'name': cleanName, 'coins': 0});
      await txn.rawInsert(
          'INSERT OR IGNORE INTO profile_settings(profile_id) VALUES(?)', [id]);
      await txn.rawInsert(
          'INSERT OR IGNORE INTO piggy_state(profile_id, balance) VALUES(?, 0)',
          [id]);
      await txn.rawInsert(
          'INSERT OR IGNORE INTO streak_state(profile_id) VALUES(?)', [id]);
      // Đảo đầu tiên luôn mở cho bé mới.
      await txn.insert('island_progress', {
        'profile_id': id,
        'island_id': 'on_tap_bo_sung',
        'best_stars': 0,
        'unlocked': 1,
        'unlocked_by_parent': 0,
      });
      return id;
    });
  }

  /// Sửa tên/lớp/giới tính của hồ sơ (chỉ sửa trường được truyền).
  Future<void> updateProfile(
    int id, {
    String? name,
    int? grade,
    String? gender,
  }) async {
    final d = await db;
    final values = <String, Object?>{};
    if (name != null) values['name'] = sanitizeProfileName(name);
    if (grade != null) values['grade'] = normalizeGrade(grade);
    if (gender != null) values['gender'] = normalizeGender(gender);
    if (values.isEmpty) return;
    await d.update('profiles', values, where: 'id = ?', whereArgs: [id]);
  }

  /// Xóa hồ sơ + toàn bộ dữ liệu tiến độ của bé đó.
  /// Không xóa được hồ sơ cuối cùng. Trả về true nếu đã xóa.
  Future<bool> deleteProfile(int id) async {
    final d = await db;
    return d.transaction((txn) async {
      final countRows =
          await txn.rawQuery('SELECT COUNT(*) AS c FROM profiles');
      final total = (countRows.first['c'] as int?) ?? 0;
      if (!canDeleteProfile(totalProfiles: total)) return false;
      for (final table in _profileDataTables) {
        await txn.delete(table, where: 'profile_id = ?', whereArgs: [id]);
      }
      await txn
          .delete('profile_settings', where: 'profile_id = ?', whereArgs: [id]);
      await txn.delete('profile', where: 'id = ?', whereArgs: [id]);
      await txn.delete('profiles', where: 'id = ?', whereArgs: [id]);
      return true;
    });
  }

  /// Id hồ sơ đang dùng đã lưu (settings.active_profile_id).
  Future<int?> savedActiveProfileId() async {
    final d = await db;
    final rows = await d.query('settings',
        columns: ['active_profile_id'], where: 'id = 1', limit: 1);
    if (rows.isEmpty) return null;
    return rows.first['active_profile_id'] as int?;
  }

  Future<void> saveActiveProfileId(int id) async {
    final d = await db;
    await d.update('settings', {'active_profile_id': id}, where: 'id = 1');
  }

  /// Đọc một cài đặt theo bé đang chọn (profile_settings).
  Future<String?> _profileSetting(String column) async {
    final d = await db;
    final rows = await d.query(
      'profile_settings',
      columns: [column],
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first[column] as String?;
  }

  Future<void> _setProfileSetting(String column, String? value,
      {int? profileId}) async {
    final d = await db;
    await d.rawInsert(
      'INSERT INTO profile_settings(profile_id, $column) VALUES(?, ?) '
      'ON CONFLICT(profile_id) DO UPDATE SET $column = excluded.$column',
      [profileId ?? activeProfileId, value],
    );
  }

  // --- Tiến độ bài học ---
  Future<void> markPracticeDone(String islandId, String lessonId) async {
    final d = await db;
    // UPSERT để không xóa cờ lesson_viewed khi ghi đè.
    await d.rawInsert(
      'INSERT INTO progress(profile_id, island_id, lesson_id, practice_done, last_played) '
      'VALUES(?, ?, ?, 1, ?) '
      'ON CONFLICT(profile_id, island_id, lesson_id) DO UPDATE SET '
      'practice_done = 1, last_played = excluded.last_played',
      [
        activeProfileId,
        islandId,
        lessonId,
        DateTime.now().millisecondsSinceEpoch
      ],
    );
  }

  /// Đánh dấu đã xem bài Học. Trả về true nếu đây là lần xem đầu tiên
  /// (để tính nhiệm vụ `new_lesson`).
  Future<bool> markLessonViewed(String islandId, String lessonId) async {
    final d = await db;
    final before = await d.query(
      'progress',
      columns: ['lesson_viewed'],
      where: 'profile_id = ? AND island_id = ? AND lesson_id = ?',
      whereArgs: [activeProfileId, islandId, lessonId],
      limit: 1,
    );
    final firstTime =
        before.isEmpty || ((before.first['lesson_viewed'] as int?) ?? 0) == 0;
    await d.rawInsert(
      'INSERT INTO progress(profile_id, island_id, lesson_id, lesson_viewed) '
      'VALUES(?, ?, ?, 1) '
      'ON CONFLICT(profile_id, island_id, lesson_id) DO UPDATE SET lesson_viewed = 1',
      [activeProfileId, islandId, lessonId],
    );
    return firstTime;
  }

  /// Còn bài Học nào chưa xem không (cho nhiệm vụ `new_lesson`).
  Future<bool> hasUnviewedLesson() async {
    final d = await db;
    final rows = await d.rawQuery(
      'SELECT COUNT(*) AS c FROM content_lessons cl '
      'WHERE cl.kind = ? AND NOT EXISTS ('
      'SELECT 1 FROM progress p WHERE p.profile_id = ? '
      'AND p.lesson_id = cl.lesson_id '
      'AND p.lesson_viewed = 1)',
      ['lesson', activeProfileId],
    );
    return ((rows.first['c'] as int?) ?? 0) > 0;
  }

  Future<Set<String>> viewedLessonIds(String islandId) async {
    final d = await db;
    final rows = await d.query(
      'progress',
      columns: ['lesson_id'],
      where: 'profile_id = ? AND island_id = ? AND lesson_viewed = 1',
      whereArgs: [activeProfileId, islandId],
    );
    return rows.map((r) => r['lesson_id'] as String).toSet();
  }

  Future<Set<String>> doneLessonIds(String islandId) async {
    final d = await db;
    final rows = await d.query(
      'progress',
      columns: ['lesson_id'],
      where: 'profile_id = ? AND island_id = ? AND practice_done = 1',
      whereArgs: [activeProfileId, islandId],
    );
    return rows.map((r) => r['lesson_id'] as String).toSet();
  }

  // --- Tiến độ đảo (sao / mở khóa) ---
  Future<Map<String, IslandProgress>> allIslandProgress(
      {int? profileId}) async {
    final d = await db;
    final rows = await d.query(
      'island_progress',
      where: 'profile_id = ?',
      whereArgs: [profileId ?? activeProfileId],
    );
    final map = <String, IslandProgress>{};
    for (final r in rows) {
      final id = r['island_id'] as String;
      map[id] = IslandProgress(
        islandId: id,
        bestStars: (r['best_stars'] as int?) ?? 0,
        unlocked: ((r['unlocked'] as int?) ?? 0) == 1,
        unlockedByParent: ((r['unlocked_by_parent'] as int?) ?? 0) == 1,
      );
    }
    return map;
  }

  Future<void> saveBestStars(String islandId, int stars) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final current = await d.query(
      'island_progress',
      columns: ['best_stars'],
      where: 'profile_id = ? AND island_id = ?',
      whereArgs: [activeProfileId, islandId],
    );
    final old =
        current.isEmpty ? 0 : (current.first['best_stars'] as int? ?? 0);
    final best = stars > old ? stars : old;
    // UPSERT: giữ nguyên unlocked_by_parent + completed_at.
    await d.rawInsert(
      'INSERT INTO island_progress(profile_id, island_id, best_stars, unlocked, last_played) '
      'VALUES(?, ?, ?, 1, ?) '
      'ON CONFLICT(profile_id, island_id) DO UPDATE SET '
      'best_stars = excluded.best_stars, unlocked = 1, '
      'last_played = excluded.last_played',
      [activeProfileId, islandId, best, now],
    );
  }

  /// Ghi thời điểm lần đầu đạt ≥1 sao ở Thử thách (cho huy hiệu đảo).
  Future<void> markIslandCompleted(String islandId) async {
    final d = await db;
    await d.rawUpdate(
      'UPDATE island_progress SET completed_at = ? '
      'WHERE profile_id = ? AND island_id = ? AND completed_at IS NULL',
      [DateTime.now().millisecondsSinceEpoch, activeProfileId, islandId],
    );
  }

  /// Mở đảo kế tiếp khi đạt ≥1 sao ở đảo [islandId].
  /// Giữ nguyên sao tốt nhất nếu đảo sau đã có sao.
  Future<void> unlockNextIsland(String islandId, String nextIslandId) async {
    final d = await db;
    final current = await d.query(
      'island_progress',
      columns: ['best_stars', 'unlocked_by_parent'],
      where: 'profile_id = ? AND island_id = ?',
      whereArgs: [activeProfileId, nextIslandId],
    );
    final best =
        current.isEmpty ? 0 : (current.first['best_stars'] as int? ?? 0);
    final byParent = current.isEmpty
        ? 0
        : (current.first['unlocked_by_parent'] as int? ?? 0);
    await d.rawInsert(
      'INSERT INTO island_progress(profile_id, island_id, best_stars, unlocked, unlocked_by_parent, last_played) '
      'VALUES(?, ?, ?, 1, ?, ?) '
      'ON CONFLICT(profile_id, island_id) DO UPDATE SET '
      'unlocked = 1, last_played = excluded.last_played',
      [
        activeProfileId,
        nextIslandId,
        best,
        byParent,
        DateTime.now().millisecondsSinceEpoch
      ],
    );
  }

  Future<void> setParentUnlock(String islandId, bool unlocked,
      {int? profileId}) async {
    final pid = profileId ?? activeProfileId;
    final d = await db;
    final current = await d.query(
      'island_progress',
      where: 'profile_id = ? AND island_id = ?',
      whereArgs: [pid, islandId],
    );
    final best =
        current.isEmpty ? 0 : (current.first['best_stars'] as int? ?? 0);
    await d.rawInsert(
      'INSERT INTO island_progress(profile_id, island_id, best_stars, unlocked, unlocked_by_parent, last_played) '
      'VALUES(?, ?, ?, ?, ?, ?) '
      'ON CONFLICT(profile_id, island_id) DO UPDATE SET '
      'unlocked = excluded.unlocked, '
      'unlocked_by_parent = excluded.unlocked_by_parent, '
      'last_played = excluded.last_played',
      [
        pid,
        islandId,
        best,
        unlocked ? 1 : 0,
        unlocked ? 1 : 0,
        DateTime.now().millisecondsSinceEpoch,
      ],
    );
  }

  // --- Nhật ký trả lời ---
  /// Ghi một lần trả lời, đồng thời cập nhật:
  /// - skill_stats theo tag chính của câu (kỹ năng yếu nhất cho gợi ý học);
  /// - review_box: sai → vào hộp 1, hẹn ôn sau 1 ngày; đúng trong lượt
  ///   ôn (mode 'review') → lên hộp / tốt nghiệp.
  Future<void> logAnswer(
    String questionId,
    bool correct,
    String mode, {
    String? reserveId,
  }) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await d.insert('answer_log', {
      'profile_id': activeProfileId,
      'question_id': questionId,
      'correct': correct ? 1 : 0,
      'answered_at': now,
      'mode': mode,
      if (reserveId != null) 'reserve_id': reserveId,
    });

    // Kỹ năng chính = tag đầu tiên của câu trong kho nội dung.
    final qRows = await d.query(
      'content_questions',
      columns: ['tags_json'],
      where: 'id = ?',
      whereArgs: [questionId],
      limit: 1,
    );
    String? skill;
    if (qRows.isNotEmpty) {
      final raw = qRows.first['tags_json'] as String?;
      if (raw != null && raw.isNotEmpty) {
        try {
          final tags = jsonDecode(raw);
          if (tags is List && tags.isNotEmpty) skill = '${tags.first}';
        } catch (_) {
          skill = null;
        }
      }
    }
    if (skill != null && skill.isNotEmpty) {
      // Ghi theo kỹ năng chuẩn hóa (13 kỹ năng) thay vì tag thô của
      // câu, tránh skill_stats phình thành hàng chục biến thể tag.
      final skillId = skillForTag(skill);
      await d.rawInsert(
        'INSERT INTO skill_stats(profile_id, skill, correct_count, wrong_count, last_at) '
        'VALUES(?, ?, ?, ?, ?) '
        'ON CONFLICT(profile_id, skill) DO UPDATE SET '
        'correct_count = correct_count + excluded.correct_count, '
        'wrong_count = wrong_count + excluded.wrong_count, '
        'last_at = excluded.last_at',
        [activeProfileId, skillId, correct ? 1 : 0, correct ? 0 : 1, now],
      );
      // F4: cửa sổ 20 câu gần nhất theo kỹ năng chuẩn hóa.
      await d.insert('skill_window', {
        'profile_id': activeProfileId,
        'skill': skillId,
        'at': now,
        'ok': correct ? 1 : 0,
      });
      await d.rawDelete(
        'DELETE FROM skill_window WHERE profile_id = ? AND skill = ? AND rowid NOT IN '
        '(SELECT rowid FROM skill_window WHERE profile_id = ? AND skill = ? '
        'ORDER BY at DESC, rowid DESC LIMIT 20)',
        [activeProfileId, skillId, activeProfileId, skillId],
      );
    }

    // Hộp ôn Leitner.
    final boxRows = await d.query(
      'review_box',
      where: 'profile_id = ? AND question_id = ?',
      whereArgs: [activeProfileId, questionId],
      limit: 1,
    );
    if (!correct) {
      final wrong = boxRows.isEmpty
          ? 1
          : ((boxRows.first['wrong_count'] as int?) ?? 0) + 1;
      await d.insert(
        'review_box',
        {
          'profile_id': activeProfileId,
          'question_id': questionId,
          'wrong_count': wrong,
          'box': 1,
          'next_review_at': nextReviewAt(1, now),
        },
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } else if (mode == 'review' && boxRows.isNotEmpty) {
      final currentBox = (boxRows.first['box'] as int?) ?? 1;
      final nb = nextBox(currentBox, true);
      if (nb == 0) {
        await d.delete('review_box',
            where: 'profile_id = ? AND question_id = ?',
            whereArgs: [activeProfileId, questionId]);
        // F4: đếm câu tốt nghiệp hộp ôn cho huy hiệu «Trí nhớ cá voi».
        await d.rawInsert(
          'INSERT INTO badge_counters(profile_id, key, value) VALUES(?, ?, 1) '
          'ON CONFLICT(profile_id, key) DO UPDATE SET value = value + 1',
          [activeProfileId, 'graduated'],
        );
      } else {
        await d.update(
          'review_box',
          {'box': nb, 'next_review_at': nextReviewAt(nb, now)},
          where: 'profile_id = ? AND question_id = ?',
          whereArgs: [activeProfileId, questionId],
        );
      }
    }
  }

  /// Các mục trong hộp ôn đã đến hạn (thuần dữ liệu, logic chọn ở review_logic).
  Future<List<ReviewEntry>> reviewEntries({int? profileId}) async {
    final d = await db;
    final rows = await d.query(
      'review_box',
      where: 'profile_id = ?',
      whereArgs: [profileId ?? activeProfileId],
    );
    return rows
        .map((r) => ReviewEntry(
              questionId: r['question_id'] as String,
              box: (r['box'] as int?) ?? 1,
              nextReviewAtMs: r['next_review_at'] as int?,
              wrongCount: (r['wrong_count'] as int?) ?? 0,
            ))
        .toList();
  }

  Future<int> dueReviewCount({int? profileId}) async {
    final now = DateTime.now().millisecondsSinceEpoch;
    final entries = await reviewEntries(profileId: profileId);
    return entries
        .where((e) => e.nextReviewAtMs == null || e.nextReviewAtMs! <= now)
        .length;
  }

  /// Thống kê kỹ năng của hồ sơ đang chọn, chỉ gồm kỹ năng thuộc
  /// chương trình lớp của bé (bảng cứng [skillsForGrade], không
  /// phụ thuộc nội dung đã tải). Dữ liệu bẩn đã ghi trước đây (vd
  /// kỹ năng lớp 5 lọt vào hồ sơ lớp 3 qua mini game) vì thế không
  /// còn hiện ở gợi ý «Cần luyện thêm», nhiệm vụ weak_skill và
  /// bảng phụ huynh. Không xóa dữ liệu, chỉ lọc khi đọc. (Bản cũ
  /// lọc theo câu hỏi đã tải và trả nguyên khi chưa tải nội dung
  /// lớp này — chính là đường lọt nhiệm vụ «Số thập phân» cho Q
  /// lớp 3 ngày 09/12/2026.)
  Future<List<SkillStat>> skillStats({int? profileId}) async {
    final pid = profileId ?? activeProfileId;
    final d = await db;
    final rows = await d.query(
      'skill_stats',
      where: 'profile_id = ?',
      whereArgs: [pid],
    );
    final raw = rows
        .map((r) => SkillStat(
              skill: r['skill'] as String,
              correct: (r['correct_count'] as int?) ?? 0,
              wrong: (r['wrong_count'] as int?) ?? 0,
            ))
        .toList();
    // Gộp tag thô về 13 kỹ năng chuẩn (skill_stats tích lũy theo
    // tag đầu của câu, nhiều biến thể) — bảng phụ huynh và gợi ý
    // «Cần luyện thêm» đều đọc qua đây nên chỉ hiện kỹ năng chuẩn.
    final stats = groupSkillStats(raw);
    if (stats.isEmpty) return stats;
    final grade = pid == activeProfileId
        ? await activeProfileGrade()
        : normalizeGrade((await profileById(pid))?.grade);
    final allowed = skillsForGrade(grade);
    return stats.where((s) => allowed.contains(s.skill)).toList();
  }

  /// Hoạt động gần đây cho bảng phụ huynh: (tổng câu đã làm, số câu đúng)
  /// trong [days] ngày qua.
  Future<({int total, int correct})> recentActivity(
      {int days = 7, int? profileId}) async {
    final d = await db;
    final since =
        DateTime.now().millisecondsSinceEpoch - days * 24 * 60 * 60 * 1000;
    final rows = await d.rawQuery(
      'SELECT COUNT(*) AS total, '
      'COALESCE(SUM(correct), 0) AS correct '
      'FROM answer_log WHERE profile_id = ? AND answered_at >= ?',
      [profileId ?? activeProfileId, since],
    );
    final r = rows.first;
    return (
      total: (r['total'] as int?) ?? 0,
      correct: (r['correct'] as int?) ?? 0,
    );
  }

  Future<void> recordQuestionExposure(
    String questionId, {
    required String kind,
  }) async {
    final profileId = activeProfileId;
    final d = await db;
    // Thay hàng để lấy thứ tự mới kể cả khi hai câu hiện cùng mili giây.
    await d.rawInsert('''
      INSERT OR REPLACE INTO question_exposure(
        profile_id, kind, question_id, seen_count
      ) VALUES (?, ?, ?, 1 + COALESCE((
        SELECT seen_count FROM question_exposure
        WHERE profile_id = ? AND kind = ? AND question_id = ?
      ), 0))
    ''', [profileId, kind, questionId, profileId, kind, questionId]);
  }

  Future<Map<String, int>> reserveLastSeen() =>
      _questionExposure('reserve', 'id');

  Future<Set<String>> shownPracticeQuestionIds() async =>
      (await _questionExposure('practice', 'id')).keys.toSet();

  Future<Map<String, int>> bossSeenCounts() =>
      _questionExposure('boss', 'seen_count');

  Future<Map<String, int>> _questionExposure(String kind, String column) async {
    final profileId = activeProfileId;
    final d = await db;
    final rows = await d.query(
      'question_exposure',
      columns: ['question_id', column],
      where: 'profile_id = ? AND kind = ?',
      whereArgs: [profileId, kind],
    );
    return {
      for (final row in rows) row['question_id'] as String: row[column] as int,
    };
  }

  Future<Set<String>> answeredQuestionIds() async {
    final d = await db;
    final rows = await d.query(
      'answer_log',
      columns: ['question_id'],
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
    );
    return rows.map((r) => r['question_id'] as String).toSet();
  }

  Future<Set<String>> wrongQuestionIds() async {
    final d = await db;
    final rows = await d.query(
      'answer_log',
      columns: ['question_id'],
      where: 'profile_id = ? AND correct = 0',
      whereArgs: [activeProfileId],
    );
    return rows.map((r) => r['question_id'] as String).toSet();
  }

  // --- Trần kỹ năng + sự kiện thống kê (GĐ2 đợt mới, DB v30) ---

  /// Trần hiện tại theo kỹ năng của bé đang chọn (kỹ năng chưa có
  /// dòng = trần mặc định 3, logic chọn câu tự hiểu).
  Future<Map<String, int>> skillCeilings() async {
    final states = await ceilingStates();
    return {for (final e in states.entries) e.key: e.value.ceiling};
  }

  /// Toàn bộ trạng thái trần (trần + bộ đếm) của bé đang chọn.
  Future<Map<String, CeilingState>> ceilingStates() async {
    final d = await db;
    final rows = await d.query(
      'skill_ceiling',
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
    );
    return {
      for (final r in rows)
        r['skill'] as String: CeilingState(
          ceiling: (r['ceiling'] as int?) ?? defaultCeiling,
          accCorrect: (r['acc_correct'] as int?) ?? 0,
          accTotal: (r['acc_total'] as int?) ?? 0,
        ),
    };
  }

  Future<void> saveCeilingState(String skill, CeilingState state) async {
    final d = await db;
    await d.insert(
      'skill_ceiling',
      {
        'profile_id': activeProfileId,
        'skill': skill,
        'ceiling': state.ceiling,
        'acc_correct': state.accCorrect,
        'acc_total': state.accTotal,
        'updated_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Câu của lượt Luyện tập gần nhất của bài này (chống lặp đề).
  Future<Set<String>> lastPracticeRoundIds(String lessonId) async {
    final d = await db;
    final rows = await d.query(
      'last_practice_round',
      columns: ['question_ids_json'],
      where: 'profile_id = ? AND lesson_id = ?',
      whereArgs: [activeProfileId, lessonId],
      limit: 1,
    );
    if (rows.isEmpty) return {};
    try {
      final ids = jsonDecode(rows.first['question_ids_json'] as String);
      if (ids is List) return ids.map((e) => '$e').toSet();
    } catch (_) {
      // Dữ liệu hỏng thì coi như chưa có lượt trước.
    }
    return {};
  }

  Future<void> saveLastPracticeRound(
      String lessonId, List<String> questionIds) async {
    final d = await db;
    await d.insert(
      'last_practice_round',
      {
        'profile_id': activeProfileId,
        'lesson_id': lessonId,
        'question_ids_json': jsonEncode(questionIds),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Đưa sự kiện thống kê vào hàng đợi chờ đồng bộ Soạn bài.
  /// Trùng event_id thì bỏ qua (chống ghi trùng).
  Future<void> enqueueEvents(List<Map<String, dynamic>> events) async {
    if (events.isEmpty) return;
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = d.batch();
    for (final e in events) {
      batch.insert(
        'event_queue',
        {
          'event_id': '${e['event_id']}',
          'profile_id': (e['profile_id'] as num?)?.toInt() ?? activeProfileId,
          'payload_json': jsonEncode(e),
          'created_at': now,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  /// Sự kiện chờ đồng bộ, cũ nhất trước, tối đa [limit] sự kiện.
  Future<List<Map<String, dynamic>>> pendingEvents({int limit = 200}) async {
    final d = await db;
    final rows = await d.query(
      'event_queue',
      columns: ['payload_json'],
      orderBy: 'created_at ASC, rowid ASC',
      limit: limit,
    );
    final out = <Map<String, dynamic>>[];
    for (final r in rows) {
      try {
        final decoded = jsonDecode(r['payload_json'] as String);
        if (decoded is Map<String, dynamic>) out.add(decoded);
      } catch (_) {
        // Payload hỏng: bỏ qua, sự kiện sẽ bị xóa khi đồng bộ
        // thành công các sự kiện khác không liên quan — để nguyên
        // ở đây tránh mất dữ liệu lặng lẽ.
      }
    }
    return out;
  }

  /// Xóa sự kiện đã được máy chủ xác nhận nhận.
  Future<void> deleteEvents(List<String> eventIds) async {
    if (eventIds.isEmpty) return;
    final d = await db;
    final marks = List.filled(eventIds.length, '?').join(',');
    await d.rawDelete(
        'DELETE FROM event_queue WHERE event_id IN ($marks)', eventIds);
  }

  Future<int> pendingEventCount() async {
    final d = await db;
    final rows =
        await d.rawQuery('SELECT COUNT(*) AS n FROM event_queue');
    return (rows.first['n'] as int?) ?? 0;
  }

  // --- Backfill thống kê cũ lên Soạn bài (một lần mỗi hồ sơ) ---
  /// Cờ "đã xếp hàng đợi backfill" lưu ở bảng khóa-giá trị riêng,
  /// tạo khi cần nên không phải nâng version DB. Cờ đặt sau khi
  /// sự kiện đã vào event_queue bền vững: hàng đợi chỉ xóa khi máy
  /// chủ xác nhận accepted_ids, mất mạng thì gửi lại, event_id xác
  /// định nên máy chủ chống trùng — không mất dữ liệu.
  Future<void> _ensureAppFlags(Database d) => d.execute(
      'CREATE TABLE IF NOT EXISTS app_flags('
      'key TEXT PRIMARY KEY, value TEXT)');

  Future<bool> statsBackfillQueued(int profileId) async {
    final d = await db;
    await _ensureAppFlags(d);
    final rows = await d.query('app_flags',
        where: 'key = ?', whereArgs: ['backfill_stats_v1_$profileId']);
    return rows.isNotEmpty;
  }

  Future<void> markStatsBackfillQueued(int profileId) async {
    final d = await db;
    await _ensureAppFlags(d);
    await d.insert(
      'app_flags',
      {
        'key': 'backfill_stats_v1_$profileId',
        'value': DateTime.now().toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Ảnh chụp thống kê cũ của một hồ sơ để gửi backfill: kỹ năng
  /// (gộp + lọc theo lớp như bảng phụ huynh), số câu theo ngày,
  /// bài đã hoàn thành kèm sao của đảo. Đảo có sao nhưng không còn
  /// dòng bài hoàn thành (vd chỉ qua boss) vẫn có một dòng
  /// lesson_id rỗng để không mất sao.
  Future<
      ({
        List<SkillStat> skills,
        List<({String date, int answers})> days,
        List<
            ({
              String islandId,
              String lessonId,
              bool practiceDone,
              int bestStars,
              int? lastPlayedMs
            })> progress,
      })> statsBackfillSnapshot(int profileId) async {
    final d = await db;
    final skills = await skillStats(profileId: profileId);
    final dayRows = await d.query('daily_activity',
        where: 'profile_id = ? AND answers > 0',
        whereArgs: [profileId],
        orderBy: 'date ASC');
    final islandRows = await d.query('island_progress',
        where: 'profile_id = ?', whereArgs: [profileId]);
    final starsByIsland = <String, int>{
      for (final r in islandRows)
        r['island_id'] as String: (r['best_stars'] as int?) ?? 0,
    };
    final progressRows = await d.query('progress',
        where: 'profile_id = ? AND practice_done = 1',
        whereArgs: [profileId],
        orderBy: 'island_id ASC, lesson_id ASC');
    final progress = <
        ({
          String islandId,
          String lessonId,
          bool practiceDone,
          int bestStars,
          int? lastPlayedMs
        })>[
      for (final r in progressRows)
        (
          islandId: r['island_id'] as String,
          lessonId: r['lesson_id'] as String,
          practiceDone: true,
          bestStars: starsByIsland[r['island_id'] as String] ?? 0,
          lastPlayedMs: r['last_played'] as int?,
        ),
    ];
    final islandsWithLessons = progress.map((p) => p.islandId).toSet();
    for (final r in islandRows) {
      final islandId = r['island_id'] as String;
      final stars = (r['best_stars'] as int?) ?? 0;
      if (stars > 0 && !islandsWithLessons.contains(islandId)) {
        progress.add((
          islandId: islandId,
          lessonId: '',
          practiceDone: false,
          bestStars: stars,
          lastPlayedMs:
              (r['completed_at'] as int?) ?? (r['last_played'] as int?),
        ));
      }
    }
    return (
      skills: skills.where((s) => s.correct + s.wrong > 0).toList(),
      days: [
        for (final r in dayRows)
          (
            date: r['date'] as String,
            answers: (r['answers'] as int?) ?? 0,
          ),
      ],
      progress: progress,
    );
  }

  // --- Cài đặt / PIN (toàn cục, không theo bé) ---
  Future<bool> isSoundOn() async {
    final d = await db;
    final rows = await d.query('settings', columns: ['sound_on']);
    if (rows.isEmpty) return true;
    return ((rows.first['sound_on'] as int?) ?? 1) == 1;
  }

  Future<void> setSoundOn(bool value) async {
    final d = await db;
    await d.update(
      'settings',
      {'sound_on': value ? 1 : 0},
      where: 'id = 1',
    );
  }

  /// Cấu hình season mini game (JSON thô tải từ Soạn bài qua /sync/);
  /// null = chưa tải được lần nào (app ẩn thẻ trò mùa vụ).
  Future<String?> seasonJson() async {
    final d = await db;
    final rows = await d.query('settings', columns: ['season_json']);
    if (rows.isEmpty) return null;
    return rows.first['season_json'] as String?;
  }

  Future<void> saveSeasonJson(String json) async {
    final d = await db;
    await d.update(
      'settings',
      {'season_json': json},
      where: 'id = 1',
    );
  }

  /// Version gói asset đã tải về máy (phase event); 0 = chưa tải.
  Future<int> assetPackVersion() async {
    final d = await db;
    final rows = await d.query('settings', columns: ['asset_pack_version']);
    if (rows.isEmpty) return 0;
    return (rows.first['asset_pack_version'] as num?)?.toInt() ?? 0;
  }

  Future<void> saveAssetPackVersion(int version) async {
    final d = await db;
    await d.update(
      'settings',
      {'asset_pack_version': version},
      where: 'id = 1',
    );
  }

  /// Giảm hiệu ứng (tắt pháo giấy, parallax, giảm chuyển động) cho máy yếu.
  Future<bool> isReduceEffects() async {
    final d = await db;
    final rows = await d.query('settings', columns: ['reduce_effects']);
    if (rows.isEmpty) return false;
    return ((rows.first['reduce_effects'] as int?) ?? 0) == 1;
  }

  Future<void> setReduceEffects(bool value) async {
    final d = await db;
    await d.update(
      'settings',
      {'reduce_effects': value ? 1 : 0},
      where: 'id = 1',
    );
  }

  /// Nhạc nền ở bản đồ/màn đảo (F1).
  Future<bool> isMusicEnabled() async {
    final d = await db;
    final rows = await d.query('settings', columns: ['music_enabled']);
    if (rows.isEmpty) return true;
    return ((rows.first['music_enabled'] as int?) ?? 1) == 1;
  }

  Future<void> setMusicEnabled(bool value) async {
    final d = await db;
    await d.update(
      'settings',
      {'music_enabled': value ? 1 : 0},
      where: 'id = 1',
    );
  }

  /// Rung phản hồi (F1).
  Future<bool> isHapticsEnabled() async {
    final d = await db;
    final rows = await d.query('settings', columns: ['haptics_enabled']);
    if (rows.isEmpty) return true;
    return ((rows.first['haptics_enabled'] as int?) ?? 1) == 1;
  }

  Future<void> setHapticsEnabled(bool value) async {
    final d = await db;
    await d.update(
      'settings',
      {'haptics_enabled': value ? 1 : 0},
      where: 'id = 1',
    );
  }

  /// Cho phép bỏ qua câu hỏi (phụ huynh xem trước câu hỏi).
  Future<bool> isAllowSkipQuestion() async {
    final d = await db;
    final rows = await d.query('settings', columns: ['allow_skip_question']);
    if (rows.isEmpty) return false;
    return ((rows.first['allow_skip_question'] as int?) ?? 0) == 1;
  }

  Future<void> setAllowSkipQuestion(bool value) async {
    final d = await db;
    await d.update(
      'settings',
      {'allow_skip_question': value ? 1 : 0},
      where: 'id = 1',
    );
  }

  // --- F6: mini game ---
  Future<bool> isMinigameTimer() async {
    final d = await db;
    final rows = await d.query('settings', columns: ['minigame_timer']);
    if (rows.isEmpty) return false;
    return ((rows.first['minigame_timer'] as int?) ?? 0) == 1;
  }

  Future<void> setMinigameTimer(bool value) async {
    final d = await db;
    await d.update(
      'settings',
      {'minigame_timer': value ? 1 : 0},
      where: 'id = 1',
    );
  }

  /// Thời gian chờ đóng popup Tip do phụ huynh cấu hình:
  /// -1 = tự động theo độ dài tip, 0 = không chờ, >0 = cố định
  /// số giây cho cả popup.
  Future<int> tipReadSeconds() async {
    final d = await db;
    final rows = await d.query('settings', columns: ['tip_read_seconds']);
    if (rows.isEmpty) return -1;
    return (rows.first['tip_read_seconds'] as num?)?.toInt() ?? -1;
  }

  Future<void> setTipReadSeconds(int seconds) async {
    final d = await db;
    await d.update(
      'settings',
      {'tip_read_seconds': seconds < -1 ? -1 : seconds},
      where: 'id = 1',
    );
  }

  /// Kỷ lục các mini game: game_id -> (số lượt, điểm cao nhất, ngày chơi gần nhất).
  Future<Map<String, ({int plays, int bestScore, String? lastPlayed})>>
      minigameStats() async {
    final d = await db;
    final rows = await d.query(
      'minigame_stats',
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
    );
    return {
      for (final r in rows)
        r['game_id'] as String: (
          plays: (r['plays'] as int?) ?? 0,
          bestScore: (r['best_score'] as int?) ?? 0,
          lastPlayed: r['last_played'] as String?,
        ),
    };
  }

  /// Ghi 1 lượt mini game xong. Trả về true nếu [score] phá kỷ lục cũ.
  Future<bool> recordMinigamePlay(String gameId, int score) async {
    final d = await db;
    final rows = await d.query('minigame_stats',
        where: 'profile_id = ? AND game_id = ?',
        whereArgs: [activeProfileId, gameId],
        limit: 1);
    final oldBest =
        rows.isEmpty ? 0 : ((rows.first['best_score'] as int?) ?? 0);
    final now = DateTime.now();
    final today =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await d.rawInsert(
      'INSERT INTO minigame_stats(profile_id, game_id, plays, best_score, last_played) '
      'VALUES(?, ?, 1, ?, ?) '
      'ON CONFLICT(profile_id, game_id) DO UPDATE SET '
      'plays = plays + 1, '
      'best_score = MAX(best_score, excluded.best_score), '
      'last_played = excluded.last_played',
      [activeProfileId, gameId, score, today],
    );
    return score > oldBest;
  }

  /// Trạng thái độ khó tăng dần của một mini game theo hồ sơ đang
  /// chọn: (chuỗi ván đạt ngưỡng, bậc khó). Chưa có dòng kỷ lục
  /// thì (0, 0) — ván đầu luôn ở bậc dễ nhất.
  Future<({int streak, int level})> minigameDifficultyState(
      String gameId) async {
    final d = await db;
    final rows = await d.query('minigame_stats',
        columns: ['win_streak', 'difficulty_level'],
        where: 'profile_id = ? AND game_id = ?',
        whereArgs: [activeProfileId, gameId],
        limit: 1);
    if (rows.isEmpty) return (streak: 0, level: 0);
    return (
      streak: (rows.first['win_streak'] as int?) ?? 0,
      level: (rows.first['difficulty_level'] as int?) ?? 0,
    );
  }

  /// Lưu trạng thái độ khó tăng dần của một mini game theo hồ sơ
  /// đang chọn. Dòng kỷ lục thường đã được tạo bởi
  /// [recordMinigamePlay] chạy trước; chưa có thì tạo dòng mới.
  Future<void> saveMinigameDifficultyState(
      String gameId, int streak, int level) async {
    final d = await db;
    final updated = await d.update(
      'minigame_stats',
      {'win_streak': streak, 'difficulty_level': level},
      where: 'profile_id = ? AND game_id = ?',
      whereArgs: [activeProfileId, gameId],
    );
    if (updated == 0) {
      await d.insert('minigame_stats', {
        'profile_id': activeProfileId,
        'game_id': gameId,
        'plays': 0,
        'best_score': 0,
        'win_streak': streak,
        'difficulty_level': level,
      });
    }
  }

  /// Câu cá số chạm sai: tăng wrong_count cho tag so sánh số thập phân
  /// NẾU kho nội dung có câu mang cả tag chứa 'so_sanh' và tag chứa
  /// 'thap_phan' (ghi theo tag đầu của câu đó, khớp cách logAnswer ghi
  /// skill_stats). Không có tag như vậy thì bỏ qua — không tạo tag mới.
  /// Chỉ ghi cho hồ sơ lớp 5: so sánh số thập phân là kỹ năng lớp 5,
  /// hồ sơ lớp khác chơi câu cá không được sinh kỹ năng này.
  Future<void> bumpCompareDecimalWrong() async {
    if (await activeProfileGrade() != 5) return;
    final d = await db;
    final rows = await d.query('content_questions',
        columns: ['tags_json'],
        where: "tags_json LIKE '%so_sanh%' AND tags_json LIKE '%thap_phan%'",
        limit: 50);
    String? skill;
    for (final r in rows) {
      final raw = r['tags_json'] as String?;
      if (raw == null || raw.isEmpty) continue;
      try {
        final tags = jsonDecode(raw);
        if (tags is List && tags.isNotEmpty) {
          skill = '${tags.first}';
          break;
        }
      } catch (_) {
        continue;
      }
    }
    if (skill == null || skill.isEmpty) return;
    await _bumpSkillWrong(skill);
  }

  /// Câu cá số (bộ số tự nhiên) chạm sai: tăng wrong_count cho kỹ
  /// năng so sánh số tự nhiên `so_tu_nhien` (kỹ năng chuẩn, có trong
  /// kho câu lớp 3). Chỉ ghi cho hồ sơ lớp 3: hồ sơ lớp khác chơi
  /// bộ số thập phân nên dùng [bumpCompareDecimalWrong].
  Future<void> bumpCompareNaturalWrong() async {
    if (await activeProfileGrade() != 3) return;
    await _bumpSkillWrong('so_tu_nhien');
  }

  /// Tăng wrong_count của [skill] cho hồ sơ đang chọn (tạo dòng mới
  /// nếu chưa có), khớp cách logAnswer ghi skill_stats.
  Future<void> _bumpSkillWrong(String skill) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    await d.rawInsert(
      'INSERT INTO skill_stats(profile_id, skill, correct_count, wrong_count, last_at) '
      'VALUES(?, ?, 0, 1, ?) '
      'ON CONFLICT(profile_id, skill) DO UPDATE SET '
      'wrong_count = wrong_count + 1, last_at = excluded.last_at',
      [activeProfileId, skillForTag(skill), now],
    );
  }

  Future<bool> verifyPin(String pin) async {
    final d = await db;
    final rows = await d.query('settings', columns: ['parent_pin_hash']);
    if (rows.isEmpty) return pin == defaultParentPin;
    return (rows.first['parent_pin_hash'] as String?) == pinHash(pin);
  }

  /// Đổi PIN phụ huynh (lưu hash, không lưu PIN thô).
  /// Reset tiến độ không đụng tới PIN.
  Future<void> setPin(String newPin) async {
    final d = await db;
    await d.update(
      'settings',
      {'parent_pin_hash': pinHash(newPin)},
      where: 'id = 1',
    );
  }

  /// Kiểm PIN của một bé. Chưa đổi lần nào (pin_hash null) thì
  /// PIN đúng là mặc định 1111.
  Future<bool> verifyChildPin(int profileId, String pin) async {
    if (!isValidPin(pin)) return false;
    final d = await db;
    try {
      final rows = await d.query('profiles',
          columns: ['pin_hash'],
          where: 'id = ?',
          whereArgs: [profileId],
          limit: 1);
      if (rows.isEmpty) return false;
      final hash = rows.first['pin_hash'] as String?;
      if (hash == null) return pin == defaultChildPin;
      return hash == pinHash(pin);
    } catch (_) {
      // DB cũ chưa có cột (schema rút gọn trong test): mặc định.
      return pin == defaultChildPin;
    }
  }

  /// Đổi PIN của một bé (lưu hash). PIN không hợp lệ thì bỏ qua.
  Future<void> setChildPin(int profileId, String newPin) async {
    if (!isValidPin(newPin)) return;
    final d = await db;
    await d.update('profiles', {'pin_hash': pinHash(newPin)},
        where: 'id = ?', whereArgs: [profileId]);
  }

  /// Phụ huynh reset PIN của bé về mặc định 1111.
  Future<void> resetChildPin(int profileId) async {
    final d = await db;
    await d.update('profiles', {'pin_hash': null},
        where: 'id = ?', whereArgs: [profileId]);
  }

  static Future<void> _createTreasureTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS treasure_state(
        profile_id INTEGER PRIMARY KEY,
        diamonds INTEGER NOT NULL DEFAULT 0
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS treasure_events(
        profile_id INTEGER NOT NULL,
        event_id TEXT NOT NULL,
        correct INTEGER NOT NULL,
        coins INTEGER NOT NULL,
        diamonds INTEGER NOT NULL,
        outfit INTEGER NOT NULL DEFAULT 0,
        finished_at INTEGER NOT NULL,
        PRIMARY KEY(profile_id, event_id)
      )''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS treasure_items(
        profile_id INTEGER NOT NULL,
        item_id TEXT NOT NULL,
        acquired_at INTEGER NOT NULL,
        PRIMARY KEY(profile_id, item_id)
      )''');
  }

  /// Số dư kim cương Đảo Kho Báu của hồ sơ đang chọn.
  Future<int> treasureDiamonds() async {
    final d = await db;
    try {
      final rows = await d.query('treasure_state',
          columns: ['diamonds'],
          where: 'profile_id = ?',
          whereArgs: [activeProfileId],
          limit: 1);
      if (rows.isEmpty) return 0;
      return (rows.first['diamonds'] as int?) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  Future<void> _addTreasureDiamonds(DatabaseExecutor d, int amount) async {
    await d.rawInsert(
        'INSERT INTO treasure_state(profile_id, diamonds) VALUES(?, ?) '
        'ON CONFLICT(profile_id) DO UPDATE SET diamonds = diamonds + excluded.diamonds',
        [activeProfileId, amount]);
  }

  /// Bé đã nộp đợt thi này chưa (khóa 1 lần/đợt/hồ sơ).
  Future<bool> hasTreasureEvent(String eventId) async {
    if (eventId.isEmpty) return false;
    final d = await db;
    try {
      final rows = await d.query('treasure_events',
          columns: ['event_id'],
          where: 'profile_id = ? AND event_id = ?',
          whereArgs: [activeProfileId, eventId],
          limit: 1);
      return rows.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// Ghi kết quả thi thật + cộng xu/kim cương đúng một lần.
  /// Trả false nếu đợt này đã nộp trước đó (không cộng lặp).
  Future<bool> recordTreasureEvent({
    required String eventId,
    required int correct,
    required int coins,
    required int diamonds,
    required bool outfit,
    String? outfitId,
  }) async {
    final d = await db;
    return d.transaction((txn) async {
      final inserted = await txn.rawInsert(
        'INSERT OR IGNORE INTO treasure_events'
        '(profile_id, event_id, correct, coins, diamonds, outfit, finished_at) '
        'VALUES(?, ?, ?, ?, ?, ?, ?)',
        [
          activeProfileId,
          eventId,
          correct,
          coins,
          diamonds,
          outfit ? 1 : 0,
          DateTime.now().millisecondsSinceEpoch,
        ],
      );
      if (inserted == 0) return false;
      await txn.rawUpdate(
          'UPDATE profile SET coins = coins + ? WHERE id = ?',
          [coins, activeProfileId]);
      await _addTreasureDiamonds(txn, diamonds);
      // Bộ limited đạt khi thi tự vào tủ đồ của bé.
      if (outfit && outfitId != null && outfitId.isNotEmpty) {
        await txn.rawInsert(
          'INSERT OR IGNORE INTO treasure_items'
          '(profile_id, item_id, acquired_at) VALUES(?, ?, ?)',
          [activeProfileId, outfitId, DateTime.now().millisecondsSinceEpoch],
        );
      }
      return true;
    });
  }

  /// Thống kê Đảo Kho Báu: số đợt đã thi, số lần 15/15, số bộ đồ.
  Future<({int events, int perfect, int outfits})> treasureStats() async {
    final d = await db;
    try {
      final rows = await d.rawQuery(
          'SELECT COUNT(*) AS events, '
          'SUM(CASE WHEN correct >= 15 THEN 1 ELSE 0 END) AS perfect, '
          'SUM(outfit) AS outfits FROM treasure_events WHERE profile_id = ?',
          [activeProfileId]);
      final r = rows.first;
      return (
        events: (r['events'] as int?) ?? 0,
        perfect: (r['perfect'] as int?) ?? 0,
        outfits: (r['outfits'] as int?) ?? 0,
      );
    } catch (_) {
      return (events: 0, perfect: 0, outfits: 0);
    }
  }

  /// Tự nhận huy hiệu/khung mốc thành tích: ghi các mốc đã đạt
  /// vào tủ, trả về danh sách mốc MỚI nhận lần này.
  Future<List<String>> grantTreasureMilestones(
      List<String> milestoneIds) async {
    final d = await db;
    final fresh = <String>[];
    await d.transaction((txn) async {
      for (final id in milestoneIds) {
        final inserted = await txn.rawInsert(
          'INSERT OR IGNORE INTO treasure_items'
          '(profile_id, item_id, acquired_at) VALUES(?, ?, ?)',
          [activeProfileId, id, DateTime.now().millisecondsSinceEpoch],
        );
        if (inserted > 0) fresh.add(id);
      }
    });
    return fresh;
  }

  /// Vật phẩm cửa hàng đảo đã sở hữu.
  Future<Set<String>> treasureOwnedItems() async {
    final d = await db;
    try {
      final rows = await d.query('treasure_items',
          columns: ['item_id'],
          where: 'profile_id = ?',
          whereArgs: [activeProfileId]);
      return rows.map((r) => r['item_id'] as String).toSet();
    } catch (_) {
      return {};
    }
  }

  /// Mua vật phẩm bằng kim cương. Trả false nếu đã có hoặc
  /// không đủ kim cương (không trừ tiền khi thất bại).
  Future<bool> buyTreasureItem(String itemId, int price) async {
    final d = await db;
    return d.transaction((txn) async {
      final owned = await txn.query('treasure_items',
          columns: ['item_id'],
          where: 'profile_id = ? AND item_id = ?',
          whereArgs: [activeProfileId, itemId],
          limit: 1);
      if (owned.isNotEmpty) return false;
      final rows = await txn.query('treasure_state',
          columns: ['diamonds'],
          where: 'profile_id = ?',
          whereArgs: [activeProfileId],
          limit: 1);
      final balance =
          rows.isEmpty ? 0 : ((rows.first['diamonds'] as int?) ?? 0);
      if (balance < price) return false;
      await txn.rawUpdate(
          'UPDATE treasure_state SET diamonds = diamonds - ? '
          'WHERE profile_id = ?',
          [price, activeProfileId]);
      await txn.insert('treasure_items', {
        'profile_id': activeProfileId,
        'item_id': itemId,
        'acquired_at': DateTime.now().millisecondsSinceEpoch,
      });
      return true;
    });
  }

  // --- Xu + cửa hàng (SPEC giao diện mục 8, 10) ---
  Future<int> coins({int? profileId}) async {
    final d = await db;
    final rows = await d.query('profile',
        columns: ['coins'],
        where: 'id = ?',
        whereArgs: [profileId ?? activeProfileId]);
    if (rows.isEmpty) return 0;
    return (rows.first['coins'] as int?) ?? 0;
  }

  Future<void> addCoins(int amount, {int? profileId}) async {
    final d = await db;
    await d.rawUpdate(
      'UPDATE profile SET coins = coins + ? WHERE id = ?',
      [amount, profileId ?? activeProfileId],
    );
  }

  /// Nhận xu theo [key] đúng 1 lần (chống nhận lặp qua reward_log).
  /// Trả về true nếu lần này mới nhận được [amount] xu.
  Future<bool> claimReward(String key, int amount) async {
    final d = await db;
    final inserted = await d.rawInsert(
      'INSERT OR IGNORE INTO reward_log(profile_id, key, claimed_at) VALUES(?, ?, ?)',
      [activeProfileId, key, DateTime.now().millisecondsSinceEpoch],
    );
    if (inserted == 0) return false;
    await addCoins(amount);
    return true;
  }

  /// Đếm số lần đã nhận thưởng theo tiền tố khóa (vd 'practice:<lesson>:').
  Future<int> countRewards(String keyPrefix) async {
    final d = await db;
    final rows = await d.rawQuery(
      'SELECT COUNT(*) AS c FROM reward_log WHERE profile_id = ? AND key LIKE ?',
      [activeProfileId, '$keyPrefix%'],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  /// Đếm số lần đã nhận thưởng theo mẫu LIKE đầy đủ
  /// (vd 'practice:%:2026-12-04:%' — tổng mọi bài trong một ngày).
  Future<int> countRewardsLike(String pattern) async {
    final d = await db;
    final rows = await d.rawQuery(
      'SELECT COUNT(*) AS c FROM reward_log WHERE profile_id = ? AND key LIKE ?',
      [activeProfileId, pattern],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<Set<String>> ownedItemIds() async {
    final d = await db;
    final rows = await d.query(
      'owned_items',
      columns: ['item_id'],
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
    );
    return rows.map((r) => r['item_id'] as String).toSet();
  }

  Future<Set<String>> equippedItemIds() async {
    final d = await db;
    final rows = await d.query(
      'owned_items',
      columns: ['item_id'],
      where: 'profile_id = ? AND equipped = 1',
      whereArgs: [activeProfileId],
    );
    return rows.map((r) => r['item_id'] as String).toSet();
  }

  /// Mua món: đủ xu mới trừ và ghi sở hữu. Trả về true nếu mua được.
  Future<bool> buyItem(String itemId, int price) async {
    final d = await db;
    return d.transaction((txn) async {
      final rows = await txn.query('profile',
          columns: ['coins'], where: 'id = ?', whereArgs: [activeProfileId]);
      final balance = rows.isEmpty ? 0 : (rows.first['coins'] as int? ?? 0);
      if (balance < price) return false;
      final owned = await txn.query(
        'owned_items',
        where: 'profile_id = ? AND item_id = ?',
        whereArgs: [activeProfileId, itemId],
      );
      if (owned.isNotEmpty) return false;
      await txn.rawUpdate(
        'UPDATE profile SET coins = coins - ? WHERE id = ?',
        [price, activeProfileId],
      );
      await txn.insert('owned_items', {
        'profile_id': activeProfileId,
        'item_id': itemId,
        'equipped': 0,
        'acquired_at': DateTime.now().millisecondsSinceEpoch,
      });
      return true;
    });
  }

  /// Tặng món (ghi sở hữu, không trừ xu) — chuyển đổi trang phục F8.
  Future<void> grantItem(String itemId) async {
    final d = await db;
    await d.insert(
      'owned_items',
      {
        'profile_id': activeProfileId,
        'item_id': itemId,
        'equipped': 0,
        'acquired_at': DateTime.now().millisecondsSinceEpoch,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Mặc [itemId], đồng thời tháo các món cùng nhóm ([slotItemIds]).
  Future<void> equipOnly(String itemId, List<String> slotItemIds) async {
    final d = await db;
    await d.transaction((txn) async {
      for (final id in slotItemIds) {
        await txn.update(
          'owned_items',
          {'equipped': id == itemId ? 1 : 0},
          where: 'profile_id = ? AND item_id = ?',
          whereArgs: [activeProfileId, id],
        );
      }
    });
  }

  Future<void> unequip(String itemId) async {
    final d = await db;
    await d.update(
      'owned_items',
      {'equipped': 0},
      where: 'profile_id = ? AND item_id = ?',
      whereArgs: [activeProfileId, itemId],
    );
  }

  // --- F7 mục 7C: ước mơ + ống heo + đảo của tớ (v15) ---

  /// Món bé đang mơ (id trong owned_items), null = chưa chọn.
  Future<String?> wishItemId() => _profileSetting('wish_item_id');

  Future<void> setWishItemId(String? itemId) =>
      _setProfileSetting('wish_item_id', itemId);

  /// Trạng thái ống heo: số xu đang cất + tuần ISO lần nhận lãi gần nhất.
  Future<({int balance, String? lastInterestWeek})> piggyState() async {
    final d = await db;
    final rows = await d.query('piggy_state',
        where: 'profile_id = ?', whereArgs: [activeProfileId], limit: 1);
    if (rows.isEmpty) return (balance: 0, lastInterestWeek: null);
    return (
      balance: (rows.first['balance'] as int?) ?? 0,
      lastInterestWeek: rows.first['last_interest_week'] as String?,
    );
  }

  /// Cất [amount] xu từ ví vào heo. Trả về số xu thật sự cất được
  /// (kẹp theo số xu đang có; 0 nếu không cất được).
  Future<int> piggyDeposit(int amount) async {
    if (amount <= 0) return 0;
    final d = await db;
    return d.transaction((txn) async {
      final rows = await txn.query('profile',
          columns: ['coins'], where: 'id = ?', whereArgs: [activeProfileId]);
      final balance = rows.isEmpty ? 0 : (rows.first['coins'] as int? ?? 0);
      final moved = amount > balance ? balance : amount;
      if (moved <= 0) return 0;
      await txn.rawUpdate(
        'UPDATE profile SET coins = coins - ? WHERE id = ?',
        [moved, activeProfileId],
      );
      await txn.rawUpdate(
        'UPDATE piggy_state SET balance = balance + ? WHERE profile_id = ?',
        [moved, activeProfileId],
      );
      return moved;
    });
  }

  /// Rút [amount] xu từ heo về ví. Trả về số xu thật sự rút được.
  Future<int> piggyWithdraw(int amount) async {
    if (amount <= 0) return 0;
    final d = await db;
    return d.transaction((txn) async {
      final rows = await txn.query('piggy_state',
          columns: ['balance'],
          where: 'profile_id = ?',
          whereArgs: [activeProfileId],
          limit: 1);
      final balance = rows.isEmpty ? 0 : (rows.first['balance'] as int? ?? 0);
      final moved = amount > balance ? balance : amount;
      if (moved <= 0) return 0;
      await txn.rawUpdate(
        'UPDATE piggy_state SET balance = balance - ? WHERE profile_id = ?',
        [moved, activeProfileId],
      );
      await txn.rawUpdate(
        'UPDATE profile SET coins = coins + ? WHERE id = ?',
        [moved, activeProfileId],
      );
      return moved;
    });
  }

  /// Nhận lãi heo của tuần [week] (khóa `piggy:<week>` chống nhận lặp).
  /// Lãi cộng thẳng vào heo. Trả về số xu lãi nhận được (0 nếu đã
  /// nhận tuần này hoặc heo trống).
  Future<int> claimPiggyInterest(String week, int interest) async {
    if (interest <= 0) return 0;
    final d = await db;
    return d.transaction((txn) async {
      final inserted = await txn.rawInsert(
        'INSERT OR IGNORE INTO reward_log(profile_id, key, claimed_at) VALUES(?, ?, ?)',
        [activeProfileId, 'piggy:$week', DateTime.now().millisecondsSinceEpoch],
      );
      if (inserted == 0) return 0;
      await txn.rawUpdate(
        'UPDATE piggy_state SET balance = balance + ?, '
        'last_interest_week = ? WHERE profile_id = ?',
        [interest, week, activeProfileId],
      );
      return interest;
    });
  }

  /// Cấp hiện tại của từng công trình đảo của tớ.
  Future<Map<String, int>> islandBuildLevels() async {
    final d = await db;
    final rows = await d.query(
      'island_build',
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
    );
    return {
      for (final r in rows)
        r['building_id'] as String: (r['level'] as int?) ?? 0,
    };
  }

  /// Xây/nâng cấp công trình lên cấp kế với giá [price] (trừ xu trong
  /// cùng transaction). Trả về cấp mới, hoặc null nếu chưa đủ xu.
  Future<int?> upgradeIslandBuilding(String buildingId, int price) async {
    final d = await db;
    return d.transaction((txn) async {
      final coinRows = await txn.query('profile',
          columns: ['coins'], where: 'id = ?', whereArgs: [activeProfileId]);
      final balance =
          coinRows.isEmpty ? 0 : (coinRows.first['coins'] as int? ?? 0);
      if (balance < price) return null;
      final rows = await txn.query('island_build',
          where: 'profile_id = ? AND building_id = ?',
          whereArgs: [activeProfileId, buildingId],
          limit: 1);
      final level = rows.isEmpty ? 0 : ((rows.first['level'] as int?) ?? 0);
      final next = level + 1;
      await txn.rawUpdate(
        'UPDATE profile SET coins = coins - ? WHERE id = ?',
        [price, activeProfileId],
      );
      await txn.rawInsert(
        'INSERT INTO island_build(profile_id, building_id, level) VALUES(?, ?, ?) '
        'ON CONFLICT(profile_id, building_id) DO UPDATE SET level = excluded.level',
        [activeProfileId, buildingId, next],
      );
      return next;
    });
  }

  // --- F7 mục 7C.4–7C.5: chủ đề bản đồ + bạn đồng hành (v16) ---

  /// Chủ đề bản đồ đang dùng (null = ban ngày mặc định).
  Future<String?> mapThemeId() => _profileSetting('map_theme_id');

  Future<void> setMapThemeId(String? themeId) =>
      _setProfileSetting('map_theme_id', themeId);

  /// Bạn đồng hành đang đi theo thuyền (null = chưa có bạn nào).
  Future<String?> activeCompanionId() => _profileSetting('active_companion_id');

  Future<void> setActiveCompanionId(String? companionId) =>
      _setProfileSetting('active_companion_id', companionId);

  /// Avatar đang dùng của hồ sơ đang chọn (null = mặc định theo
  /// giới tính, xem avatar_logic.resolveAvatarId).
  Future<String?> avatarId() => _profileSetting('avatar_id');

  Future<void> setAvatarId(String? avatarId) =>
      _setProfileSetting('avatar_id', avatarId);

  /// Avatar đã chọn của mọi hồ sơ (profile_id -> avatar_id) —
  /// cho bảng «Đổi bé» hiện đúng avatar từng bé.
  Future<Map<int, String?>> profileAvatarIds() async {
    final d = await db;
    final rows = await d.query(
      'profile_settings',
      columns: ['profile_id', 'avatar_id'],
    );
    return {
      for (final r in rows) r['profile_id'] as int: r['avatar_id'] as String?,
    };
  }

  /// Cấp hiện tại của từng bạn đồng hành (0 = chưa có bạn).
  Future<Map<String, int>> companionLevels() async {
    final d = await db;
    final rows = await d.query(
      'companions',
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
    );
    return {
      for (final r in rows)
        r['companion_id'] as String: (r['level'] as int?) ?? 0,
    };
  }

  /// Mua/nâng cấp bạn đồng hành lên cấp kế với giá [price] (trừ xu
  /// trong cùng transaction). Trả về cấp mới, hoặc null nếu chưa
  /// đủ xu. Không có đói/buồn/chết — chỉ lên cấp, không bao giờ
  /// xuống cấp.
  Future<int?> upgradeCompanion(String companionId, int price) async {
    final d = await db;
    return d.transaction((txn) async {
      final coinRows = await txn.query('profile',
          columns: ['coins'], where: 'id = ?', whereArgs: [activeProfileId]);
      final balance =
          coinRows.isEmpty ? 0 : (coinRows.first['coins'] as int? ?? 0);
      if (balance < price) return null;
      final rows = await txn.query('companions',
          where: 'profile_id = ? AND companion_id = ?',
          whereArgs: [activeProfileId, companionId],
          limit: 1);
      final level = rows.isEmpty ? 0 : ((rows.first['level'] as int?) ?? 0);
      final next = level + 1;
      await txn.rawUpdate(
        'UPDATE profile SET coins = coins - ? WHERE id = ?',
        [price, activeProfileId],
      );
      await txn.rawInsert(
        'INSERT INTO companions(profile_id, companion_id, level) VALUES(?, ?, ?) '
        'ON CONFLICT(profile_id, companion_id) DO UPDATE SET level = excluded.level',
        [activeProfileId, companionId, next],
      );
      return next;
    });
  }

  // --- Nhiệm vụ ngày + chuỗi ngày (F2) ---

  /// Số câu đã trả lời trong ngày [date] (YYYY-MM-DD).
  Future<int> dailyAnswers(String date) async {
    final d = await db;
    final rows = await d.query('daily_activity',
        where: 'profile_id = ? AND date = ?',
        whereArgs: [activeProfileId, date],
        limit: 1);
    if (rows.isEmpty) return 0;
    return (rows.first['answers'] as int?) ?? 0;
  }

  /// Tăng số câu trong ngày, trả về tổng mới.
  Future<int> bumpDailyAnswers(String date) async {
    final d = await db;
    await d.rawInsert(
      'INSERT INTO daily_activity(profile_id, date, answers) VALUES(?, ?, 1) '
      'ON CONFLICT(profile_id, date) DO UPDATE SET answers = answers + 1',
      [activeProfileId, date],
    );
    return dailyAnswers(date);
  }

  Future<List<Map<String, Object?>>> questsForDate(String date,
      {int? profileId}) async {
    final d = await db;
    return d.query('daily_quest',
        where: 'profile_id = ? AND date = ?',
        whereArgs: [profileId ?? activeProfileId, date],
        orderBy: 'rowid');
  }

  Future<void> insertQuest(
      String date, String questId, int target, String? extra,
      {int? profileId}) async {
    final d = await db;
    await d.rawInsert(
      'INSERT OR IGNORE INTO daily_quest(profile_id, date, quest_id, target, extra) '
      'VALUES(?, ?, ?, ?, ?)',
      [profileId ?? activeProfileId, date, questId, target, extra],
    );
  }

  /// Đổi kỹ năng gắn với nhiệm vụ weak_skill (tự sửa nhiệm vụ đã
  /// chốt sai lớp) và đặt lại tiến độ về 0.
  Future<void> updateQuestExtra(
      String date, String questId, String? extra,
      {int? profileId}) async {
    final d = await db;
    await d.update(
      'daily_quest',
      {'extra': extra, 'progress': 0},
      where: 'profile_id = ? AND date = ? AND quest_id = ?',
      whereArgs: [profileId ?? activeProfileId, date, questId],
    );
  }

  Future<void> deleteQuest(String date, String questId,
      {int? profileId}) async {
    final d = await db;
    await d.delete(
      'daily_quest',
      where: 'profile_id = ? AND date = ? AND quest_id = ?',
      whereArgs: [profileId ?? activeProfileId, date, questId],
    );
  }

  /// Đặt tiến độ nhiệm vụ (không vượt mục tiêu, không giảm).
  Future<void> setQuestProgress(
      String date, String questId, int progress) async {
    final d = await db;
    await d.rawUpdate(
      'UPDATE daily_quest SET progress = MIN(target, MAX(progress, ?)) '
      'WHERE profile_id = ? AND date = ? AND quest_id = ?',
      [progress, activeProfileId, date, questId],
    );
  }

  Future<void> markQuestClaimed(String date, String questId) async {
    final d = await db;
    await d.update(
      'daily_quest',
      {'claimed': 1},
      where: 'profile_id = ? AND date = ? AND quest_id = ?',
      whereArgs: [activeProfileId, date, questId],
    );
  }

  Future<Map<String, Object?>?> streakRow({int? profileId}) async {
    final d = await db;
    final rows = await d.query('streak_state',
        where: 'profile_id = ?',
        whereArgs: [profileId ?? activeProfileId],
        limit: 1);
    return rows.isEmpty ? null : rows.first;
  }

  Future<void> saveStreakRow({
    required int current,
    required int best,
    required String? lastActive,
    required int shields,
    required String? runStart,
    String? month,
    int missedDays = 0,
    int cycle = 0,
  }) async {
    final d = await db;
    await d.rawInsert(
      'INSERT INTO streak_state(profile_id, current, best, last_active, shields, run_start, month, missed_days, cycle) '
      'VALUES(?, ?, ?, ?, ?, ?, ?, ?, ?) '
      'ON CONFLICT(profile_id) DO UPDATE SET current = excluded.current, '
      'best = excluded.best, last_active = excluded.last_active, '
      'shields = excluded.shields, run_start = excluded.run_start, '
      'month = excluded.month, missed_days = excluded.missed_days, '
      'cycle = excluded.cycle',
      [
        activeProfileId,
        current,
        best,
        lastActive,
        shields,
        runStart,
        month,
        missedDays,
        cycle
      ],
    );
  }

  // --- Chai thư từ ba (F3) ---

  Future<Set<String>> bottleIds() async {
    final d = await db;
    final rows = await d.query(
      'bottle_messages',
      columns: ['id'],
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
    );
    return rows.map((r) => r['id'] as String).toSet();
  }

  /// Số thư đã nhận trong khoảng [fromMs, toMs).
  Future<int> bottlesReceivedBetween(int fromMs, int toMs) async {
    final d = await db;
    final rows = await d.rawQuery(
      'SELECT COUNT(*) AS c FROM bottle_messages '
      'WHERE profile_id = ? AND received_at >= ? AND received_at < ?',
      [activeProfileId, fromMs, toMs],
    );
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<void> insertBottleMessage(
      String id, String text, int coins, int receivedAtMs) async {
    final d = await db;
    await d.rawInsert(
      'INSERT OR IGNORE INTO bottle_messages(profile_id, id, text, coins, received_at) '
      'VALUES(?, ?, ?, ?, ?)',
      [activeProfileId, id, text, coins, receivedAtMs],
    );
  }

  /// Mọi thư, mới nhất trước.
  Future<List<Map<String, Object?>>> bottleMessages() async {
    final d = await db;
    return d.query(
      'bottle_messages',
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
      orderBy: 'received_at DESC',
    );
  }

  Future<int> unopenedBottleCount() async {
    final d = await db;
    final rows = await d.rawQuery(
        'SELECT COUNT(*) AS c FROM bottle_messages '
        'WHERE profile_id = ? AND opened_at IS NULL',
        [activeProfileId]);
    return (rows.first['c'] as int?) ?? 0;
  }

  /// Mở thư lần đầu: ghi opened_at và nhận xu (nếu có) đúng 1 lần.
  /// Trả về số xu vừa nhận (0 nếu đã mở/đã nhận trước đó).
  Future<int> openBottleMessage(String id) async {
    final d = await db;
    final rows = await d.query('bottle_messages',
        where: 'profile_id = ? AND id = ?',
        whereArgs: [activeProfileId, id],
        limit: 1);
    if (rows.isEmpty) return 0;
    final row = rows.first;
    if (row['opened_at'] == null) {
      await d.update(
        'bottle_messages',
        {'opened_at': DateTime.now().millisecondsSinceEpoch},
        where: 'profile_id = ? AND id = ?',
        whereArgs: [activeProfileId, id],
      );
    }
    final coins = (row['coins'] as int?) ?? 0;
    final claimed = ((row['claimed'] as int?) ?? 0) == 1;
    if (coins > 0 && !claimed) {
      final got = await claimReward('bottle:$id', coins);
      await d.update('bottle_messages', {'claimed': 1},
          where: 'profile_id = ? AND id = ?', whereArgs: [activeProfileId, id]);
      return got ? coins : 0;
    }
    return 0;
  }

  // --- Huy hiệu (F4) ---

  /// Cửa sổ 20 câu gần nhất theo kỹ năng: skill -> [(atMs, ok)] cũ→mới.
  Future<Map<String, List<(int, bool)>>> skillWindows({int? profileId}) async {
    final d = await db;
    final rows = await d.query(
      'skill_window',
      where: 'profile_id = ?',
      whereArgs: [profileId ?? activeProfileId],
      orderBy: 'at ASC, rowid ASC',
    );
    final out = <String, List<(int, bool)>>{};
    for (final r in rows) {
      out.putIfAbsent(r['skill'] as String, () => []).add((
        (r['at'] as int?) ?? 0,
        ((r['ok'] as int?) ?? 0) == 1,
      ));
    }
    return out;
  }

  Future<Set<String>> earnedBadgeIds() async {
    final d = await db;
    final rows = await d.query(
      'badges',
      columns: ['badge_id'],
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
    );
    return rows.map((r) => r['badge_id'] as String).toSet();
  }

  Future<List<Map<String, Object?>>> badges() async {
    final d = await db;
    return d.query(
      'badges',
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
      orderBy: 'earned_at DESC',
    );
  }

  /// Cấp huy hiệu idempotent: trả true nếu mới cấp (lúc đó mới thưởng xu).
  Future<bool> awardBadge(String badgeId) async {
    final d = await db;
    final n = await d.rawInsert(
      'INSERT OR IGNORE INTO badges(profile_id, badge_id, earned_at) VALUES(?, ?, ?)',
      [activeProfileId, badgeId, DateTime.now().millisecondsSinceEpoch],
    );
    return n > 0;
  }

  Future<void> markBadgesSeen() async {
    final d = await db;
    await d.update(
      'badges',
      {'seen': 1},
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
    );
  }

  /// Tập vật phẩm cửa hàng bé đã xem qua (bảng shop_seen, v25).
  /// Rỗng = bé chưa vào cửa hàng lần nào (chưa gieo tập đã xem).
  Future<Set<String>> seenShopItemIds() async {
    final d = await db;
    final rows = await d.query(
      'shop_seen',
      columns: ['item_id'],
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
    );
    return {for (final r in rows) r['item_id'] as String};
  }

  /// Đánh dấu đã xem các vật phẩm cửa hàng (vào cửa hàng là đánh
  /// dấu toàn bộ danh mục lúc đó để chấm đỏ «mới» tắt).
  Future<void> markShopItemsSeen(Iterable<String> itemIds) async {
    final d = await db;
    final batch = d.batch();
    for (final id in itemIds) {
      batch.insert(
        'shop_seen',
        {'profile_id': activeProfileId, 'item_id': id},
        conflictAlgorithm: ConflictAlgorithm.ignore,
      );
    }
    await batch.commit(noResult: true);
  }

  // --- Tip of the day (v26) ---

  /// Thay toàn bộ kho tip đã duyệt từ máy 92 (sync tips.json).
  /// Tip cũ không còn trong danh sách mới thì bị xóa theo.
  Future<void> saveTips(List<DailyTip> tips) async {
    final d = await db;
    await d.transaction((txn) async {
      await txn.delete('tips');
      for (final t in tips) {
        await txn.insert('tips', {
          'tip_id': t.id,
          'grade': t.grade,
          'skill': t.skill,
          'title': t.title,
          'body': t.body,
          'island_order': t.islandOrder,
          'figure_json': t.figure == null ? null : jsonEncode(t.figure),
        });
      }
    });
  }

  /// Nạp tip đã sync, lọc theo lớp [grade] (null = mọi lớp).
  Future<List<DailyTip>> loadTips({int? grade}) async {
    final d = await db;
    final rows = await d.query(
      'tips',
      where: grade == null ? null : 'grade = ?',
      whereArgs: grade == null ? null : [grade],
      orderBy: 'tip_id ASC',
    );
    return [
      for (final r in rows)
        DailyTip(
          id: r['tip_id'] as String,
          grade: (r['grade'] as num).toInt(),
          skill: r['skill'] as String,
          title: r['title'] as String,
          body: r['body'] as String,
          islandOrder: (r['island_order'] as num?)?.toInt() ?? 99,
          figure: r['figure_json'] == null
              ? null
              : Map<String, dynamic>.from(
                  jsonDecode(r['figure_json'] as String) as Map),
        ),
    ];
  }

  /// Id các tip hồ sơ đang chọn đã xem trong [days] ngày gần nhất
  /// (mặc định 7 ngày) — để popup không lặp lại tip vừa hiện.
  Future<Set<String>> recentShownTipIds({int days = 7}) async {
    final d = await db;
    final cutoff =
        DateTime.now().subtract(Duration(days: days)).millisecondsSinceEpoch;
    final rows = await d.query(
      'tip_shown',
      columns: ['tip_id'],
      where: 'profile_id = ? AND shown_at > ?',
      whereArgs: [activeProfileId, cutoff],
    );
    return {for (final r in rows) r['tip_id'] as String};
  }

  /// Ghi lại các tip vừa hiện cho hồ sơ đang chọn (cập nhật cả
  /// thời gian hiện nếu tip đã từng hiện trước đây).
  Future<void> markTipsShown(Iterable<String> tipIds) async {
    final d = await db;
    final now = DateTime.now().millisecondsSinceEpoch;
    final batch = d.batch();
    for (final id in tipIds) {
      batch.insert(
        'tip_shown',
        {'profile_id': activeProfileId, 'tip_id': id, 'shown_at': now},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  Future<int> unseenBadgeCount() async {
    final d = await db;
    final rows = await d.rawQuery(
        'SELECT COUNT(*) AS c FROM badges WHERE profile_id = ? AND seen = 0',
        [activeProfileId]);
    return (rows.first['c'] as int?) ?? 0;
  }

  Future<int> badgeCounter(String key) async {
    final d = await db;
    final rows = await d.query('badge_counters',
        where: 'profile_id = ? AND key = ?',
        whereArgs: [activeProfileId, key],
        limit: 1);
    if (rows.isEmpty) return 0;
    return (rows.first['value'] as int?) ?? 0;
  }

  /// Tăng bộ đếm huy hiệu (vd 'wish_achieved' khi mua được món ước mơ).
  Future<void> bumpBadgeCounter(String key) async {
    final d = await db;
    await d.rawInsert(
      'INSERT INTO badge_counters(profile_id, key, value) VALUES(?, ?, 1) '
      'ON CONFLICT(profile_id, key) DO UPDATE SET value = value + 1',
      [activeProfileId, key],
    );
  }

  /// Nhật ký trả lời theo thứ tự thời gian (cho detectComeback).
  Future<List<Map<String, Object?>>> answerHistory() async {
    final d = await db;
    return d.query(
      'answer_log',
      where: 'profile_id = ?',
      whereArgs: [activeProfileId],
      orderBy: 'answered_at ASC, id ASC',
    );
  }

  // --- Reset ---
  /// Reset tiến độ của một hồ sơ (mặc định hồ sơ đang chọn) —
  /// hồ sơ khác giữ nguyên.
  /// Thư (bottle_messages) không bị xóa như hành vi cũ.
  Future<void> resetProgress({int? profileId}) async {
    final d = await db;
    final pid = profileId ?? activeProfileId;
    const resetTables = [
      'progress',
      'island_progress',
      'answer_log',
      'question_exposure',
      'last_practice_round',
      'review_box',
      'skill_stats',
      'owned_items',
      'reward_log',
      'daily_activity',
      'daily_quest',
      'skill_window',
      'badges',
      'badge_counters',
      'minigame_stats',
      'island_build',
      'companions',
    ];
    for (final table in resetTables) {
      await d.delete(table, where: 'profile_id = ?', whereArgs: [pid]);
    }
    await d.rawInsert(
        'INSERT OR IGNORE INTO piggy_state(profile_id) VALUES(?)', [pid]);
    await d.rawUpdate(
      'UPDATE piggy_state SET balance = 0, last_interest_week = NULL '
      'WHERE profile_id = ?',
      [pid],
    );
    await d.rawInsert(
        'INSERT OR IGNORE INTO streak_state(profile_id) VALUES(?)', [pid]);
    await d.rawUpdate(
      'UPDATE streak_state SET current = 0, best = 0, last_active = NULL, '
      'shields = 0, run_start = NULL, month = NULL, missed_days = 0, '
      'cycle = 0 WHERE profile_id = ?',
      [pid],
    );
    await _setProfileSetting('wish_item_id', null, profileId: pid);
    await _setProfileSetting('map_theme_id', null, profileId: pid);
    await _setProfileSetting('active_companion_id', null, profileId: pid);
    // owned_items bị xóa ở trên nên avatar đã mua cũng mất —
    // về avatar mặc định theo giới tính.
    await _setProfileSetting('avatar_id', null, profileId: pid);
    await d.update('profile', {'coins': 0}, where: 'id = ?', whereArgs: [pid]);
    await d.insert('island_progress', {
      'profile_id': pid,
      'island_id': 'on_tap_bo_sung',
      'best_stars': 0,
      'unlocked': 1,
      'unlocked_by_parent': 0,
    });
  }

  Future<void> close() async {
    final existing = _db;
    _db = null;
    await existing?.close();
  }
}
