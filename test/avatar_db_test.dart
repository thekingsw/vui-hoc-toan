// Test DB thật (sqflite_common_ffi) cho avatar hồ sơ (DB v19):
// - Migration v18 → v19: thêm cột avatar_id, giữ nguyên dữ liệu cũ.
// - Lưu/đọc avatar theo từng hồ sơ, không lẫn nhau.
// - Mua avatar qua buyItem tách theo hồ sơ.
// - resetProgress xóa avatar đã chọn của hồ sơ đang chọn.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/services/database_service.dart';

/// Schema v18 (trước avatar hồ sơ): profile_settings CHƯA có
/// cột avatar_id; các bảng tiến độ đã gắn profile_id (v17).
const List<String> _v18Schema = [
  '''CREATE TABLE profiles(
    id INTEGER PRIMARY KEY AUTOINCREMENT, name TEXT NOT NULL,
    grade INTEGER NOT NULL DEFAULT 5, gender TEXT NOT NULL DEFAULT 'boy',
    mascot TEXT, created_at INTEGER NOT NULL)''',
  '''CREATE TABLE profile_settings(
    profile_id INTEGER PRIMARY KEY, wish_item_id TEXT,
    map_theme_id TEXT, active_companion_id TEXT)''',
  '''CREATE TABLE profile(
    id INTEGER PRIMARY KEY, name TEXT, coins INTEGER NOT NULL DEFAULT 0,
    xp INTEGER NOT NULL DEFAULT 0, streak_days INTEGER NOT NULL DEFAULT 0,
    last_active_date TEXT, mascot_skin TEXT, unlocked_items TEXT)''',
  '''CREATE TABLE settings(
    id INTEGER PRIMARY KEY, sound_on INTEGER NOT NULL DEFAULT 1,
    reduce_effects INTEGER NOT NULL DEFAULT 0,
    music_enabled INTEGER NOT NULL DEFAULT 1,
    haptics_enabled INTEGER NOT NULL DEFAULT 1,
    allow_skip_question INTEGER NOT NULL DEFAULT 0,
    minigame_timer INTEGER NOT NULL DEFAULT 0,
    wish_item_id TEXT, map_theme_id TEXT, active_companion_id TEXT,
    daily_limit_minutes INTEGER, parent_pin_hash TEXT NOT NULL,
    active_profile_id INTEGER NOT NULL DEFAULT 1)''',
  '''CREATE TABLE progress(
    profile_id INTEGER NOT NULL, island_id TEXT NOT NULL,
    lesson_id TEXT NOT NULL, practice_done INTEGER NOT NULL DEFAULT 0,
    lesson_viewed INTEGER NOT NULL DEFAULT 0, last_played INTEGER,
    PRIMARY KEY (profile_id, island_id, lesson_id))''',
  '''CREATE TABLE island_progress(
    profile_id INTEGER NOT NULL, island_id TEXT NOT NULL,
    best_stars INTEGER NOT NULL DEFAULT 0,
    unlocked INTEGER NOT NULL DEFAULT 0,
    unlocked_by_parent INTEGER NOT NULL DEFAULT 0,
    last_played INTEGER, completed_at INTEGER,
    PRIMARY KEY (profile_id, island_id))''',
  '''CREATE TABLE answer_log(
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    profile_id INTEGER NOT NULL DEFAULT 1, question_id TEXT NOT NULL,
    correct INTEGER NOT NULL, answered_at INTEGER NOT NULL,
    mode TEXT NOT NULL)''',
  '''CREATE TABLE review_box(
    profile_id INTEGER NOT NULL, question_id TEXT NOT NULL,
    wrong_count INTEGER NOT NULL DEFAULT 0, next_review_at INTEGER,
    box INTEGER NOT NULL DEFAULT 1,
    PRIMARY KEY (profile_id, question_id))''',
  '''CREATE TABLE skill_stats(
    profile_id INTEGER NOT NULL, skill TEXT NOT NULL,
    correct_count INTEGER NOT NULL DEFAULT 0,
    wrong_count INTEGER NOT NULL DEFAULT 0, last_at INTEGER,
    PRIMARY KEY (profile_id, skill))''',
  '''CREATE TABLE skill_window(
    profile_id INTEGER NOT NULL DEFAULT 1, skill TEXT NOT NULL,
    at INTEGER NOT NULL, ok INTEGER NOT NULL)''',
  '''CREATE TABLE owned_items(
    profile_id INTEGER NOT NULL, item_id TEXT NOT NULL,
    equipped INTEGER NOT NULL DEFAULT 0, acquired_at INTEGER,
    PRIMARY KEY (profile_id, item_id))''',
  '''CREATE TABLE reward_log(
    profile_id INTEGER NOT NULL, key TEXT NOT NULL, claimed_at INTEGER,
    PRIMARY KEY (profile_id, key))''',
  '''CREATE TABLE daily_activity(
    profile_id INTEGER NOT NULL, date TEXT NOT NULL,
    answers INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (profile_id, date))''',
  '''CREATE TABLE daily_quest(
    profile_id INTEGER NOT NULL, date TEXT NOT NULL,
    quest_id TEXT NOT NULL, target INTEGER NOT NULL,
    progress INTEGER NOT NULL DEFAULT 0, extra TEXT,
    claimed INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY(profile_id, date, quest_id))''',
  '''CREATE TABLE streak_state(
    profile_id INTEGER PRIMARY KEY, current INTEGER NOT NULL DEFAULT 0,
    best INTEGER NOT NULL DEFAULT 0, last_active TEXT,
    shields INTEGER NOT NULL DEFAULT 0, run_start TEXT)''',
  '''CREATE TABLE bottle_messages(
    profile_id INTEGER NOT NULL, id TEXT NOT NULL, text TEXT NOT NULL,
    coins INTEGER NOT NULL DEFAULT 0, received_at INTEGER NOT NULL,
    opened_at INTEGER, claimed INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (profile_id, id))''',
  '''CREATE TABLE badges(
    profile_id INTEGER NOT NULL, badge_id TEXT NOT NULL,
    earned_at INTEGER NOT NULL, seen INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (profile_id, badge_id))''',
  '''CREATE TABLE badge_counters(
    profile_id INTEGER NOT NULL, key TEXT NOT NULL,
    value INTEGER NOT NULL DEFAULT 0, PRIMARY KEY (profile_id, key))''',
  '''CREATE TABLE minigame_stats(
    profile_id INTEGER NOT NULL, game_id TEXT NOT NULL,
    plays INTEGER NOT NULL DEFAULT 0, best_score INTEGER NOT NULL DEFAULT 0,
    last_played TEXT, PRIMARY KEY (profile_id, game_id))''',
  '''CREATE TABLE piggy_state(
    profile_id INTEGER PRIMARY KEY, balance INTEGER NOT NULL DEFAULT 0,
    last_interest_week TEXT)''',
  '''CREATE TABLE island_build(
    profile_id INTEGER NOT NULL, building_id TEXT NOT NULL,
    level INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (profile_id, building_id))''',
  '''CREATE TABLE companions(
    profile_id INTEGER NOT NULL, companion_id TEXT NOT NULL,
    level INTEGER NOT NULL DEFAULT 0,
    PRIMARY KEY (profile_id, companion_id))''',
  '''CREATE TABLE content_islands(
    island_id TEXT PRIMARY KEY, title TEXT NOT NULL,
    ord INTEGER NOT NULL DEFAULT 0, version INTEGER NOT NULL DEFAULT 0,
    grade INTEGER NOT NULL DEFAULT 5)''',
];

Future<void> _createV18Database(String path) async {
  final db = await openDatabase(path, version: 18, onCreate: (db, v) async {
    for (final sql in _v18Schema) {
      await db.execute(sql);
    }
    await db.insert('profiles', {
      'id': 1,
      'name': 'Bé',
      'grade': 5,
      'gender': 'boy',
      'created_at': 1000,
    });
    await db.insert('profile_settings', {
      'profile_id': 1,
      'wish_item_id': 'boat_gold',
      'map_theme_id': 'sunset',
      'active_companion_id': 'dolphin',
    });
    await db.insert('profile', {'id': 1, 'name': 'Bé', 'coins': 555});
    await db.insert('settings', {
      'id': 1,
      'parent_pin_hash': pinHash(defaultParentPin),
      'active_profile_id': 1,
    });
    await db.insert('island_progress', {
      'profile_id': 1,
      'island_id': 'on_tap_bo_sung',
      'best_stars': 3,
      'unlocked': 1,
      'unlocked_by_parent': 0,
    });
    await db.rawInsert(
        'INSERT OR IGNORE INTO piggy_state(profile_id) VALUES(1)');
    await db.rawInsert(
        'INSERT OR IGNORE INTO streak_state(profile_id) VALUES(1)');
  });
  await db.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late AppDatabase appDb;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('avatar_db_test');
    AppDatabase.testDatabasePath = '${tempDir.path}/test.db';
    appDb = AppDatabase.instance;
    appDb.activeProfileId = 1;
  });

  tearDown(() async {
    await appDb.close();
    AppDatabase.testDatabasePath = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('migration v18 → v19: thêm avatar_id, giữ nguyên dữ liệu cũ',
      () async {
    await _createV18Database(AppDatabase.testDatabasePath!);
    await appDb.db;

    expect(await appDb.avatarId(), isNull);
    expect(await appDb.wishItemId(), 'boat_gold');
    expect(await appDb.mapThemeId(), 'sunset');
    expect(await appDb.activeCompanionId(), 'dolphin');
    expect(await appDb.coins(), 555);
    expect((await appDb.allIslandProgress())['on_tap_bo_sung']?.bestStars, 3);

    await appDb.setAvatarId('panda');
    expect(await appDb.avatarId(), 'panda');
    expect(await appDb.profileAvatarIds(), {1: 'panda'});
  });

  test('avatar tách theo hồ sơ, không lẫn nhau', () async {
    await _createV18Database(AppDatabase.testDatabasePath!);
    await appDb.db;
    await appDb.setAvatarId('panda');

    final secondId =
        await appDb.createProfile(name: 'Miu', grade: 3, gender: 'girl');
    appDb.activeProfileId = secondId;
    expect(await appDb.avatarId(), isNull);
    await appDb.setAvatarId('cat');
    expect(await appDb.avatarId(), 'cat');
    expect(await appDb.profileAvatarIds(), {1: 'panda', secondId: 'cat'});

    appDb.activeProfileId = 1;
    expect(await appDb.avatarId(), 'panda');
  });

  test('mua avatar qua buyItem tách theo hồ sơ', () async {
    await _createV18Database(AppDatabase.testDatabasePath!);
    await appDb.db;

    expect(await appDb.buyItem('avatar_panda', 200), isTrue);
    expect(await appDb.coins(), 355);
    expect(await appDb.ownedItemIds(), contains('avatar_panda'));

    final secondId =
        await appDb.createProfile(name: 'Miu', grade: 3, gender: 'girl');
    appDb.activeProfileId = secondId;
    expect(await appDb.ownedItemIds(), isNot(contains('avatar_panda')));
    expect(await appDb.buyItem('avatar_panda', 200), isFalse);
    await appDb.addCoins(200);
    expect(await appDb.buyItem('avatar_panda', 200), isTrue);
    expect(await appDb.ownedItemIds(), contains('avatar_panda'));
  });

  test('resetProgress xóa avatar đã chọn + đồ đã mua của hồ sơ đang chọn',
      () async {
    await _createV18Database(AppDatabase.testDatabasePath!);
    await appDb.db;
    await appDb.buyItem('avatar_panda', 200);
    await appDb.setAvatarId('panda');

    await appDb.resetProgress();
    expect(await appDb.avatarId(), isNull);
    expect(await appDb.ownedItemIds(), isEmpty);
    expect(await appDb.coins(), 0);
  });

  test('cài mới (onCreate v19): tạo hồ sơ + chọn avatar dùng được ngay',
      () async {
    await appDb.db;
    final id =
        await appDb.createProfile(name: 'Bé', grade: 5, gender: 'boy');
    appDb.activeProfileId = id;
    expect(await appDb.avatarId(), isNull);
    await appDb.setAvatarId('rabbit');
    expect(await appDb.avatarId(), 'rabbit');
  });
}
