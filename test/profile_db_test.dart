// Test DB thật (sqflite_common_ffi) cho Đợt 4 — hồ sơ bé:
// - Migration v16 → v17: dữ liệu cũ tự gán vào hồ sơ đầu tiên,
//   không mất tiến độ/xu/cài đặt theo bé.
// - Đổi hồ sơ: số liệu tách đúng, không lẫn nhau.
// - resetProgress chỉ xóa hồ sơ đang chọn.
// - Xóa hồ sơ: xóa sạch dữ liệu của bé đó, không xóa được hồ sơ cuối.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/services/database_service.dart';

/// Schema v16 (trước Đợt 4) — đủ các bảng migration v17 đụng tới
/// + bảng nội dung cho logAnswer.
const List<String> _v16Schema = [
  '''CREATE TABLE progress(
    island_id TEXT NOT NULL, lesson_id TEXT NOT NULL,
    practice_done INTEGER NOT NULL DEFAULT 0,
    lesson_viewed INTEGER NOT NULL DEFAULT 0, last_played INTEGER,
    PRIMARY KEY (island_id, lesson_id))''',
  '''CREATE TABLE island_progress(
    island_id TEXT PRIMARY KEY, best_stars INTEGER NOT NULL DEFAULT 0,
    unlocked INTEGER NOT NULL DEFAULT 0,
    unlocked_by_parent INTEGER NOT NULL DEFAULT 0,
    last_played INTEGER, completed_at INTEGER)''',
  '''CREATE TABLE answer_log(
    id INTEGER PRIMARY KEY AUTOINCREMENT, question_id TEXT NOT NULL,
    correct INTEGER NOT NULL, answered_at INTEGER NOT NULL,
    mode TEXT NOT NULL)''',
  '''CREATE TABLE review_box(
    question_id TEXT PRIMARY KEY, wrong_count INTEGER NOT NULL DEFAULT 0,
    next_review_at INTEGER, box INTEGER NOT NULL DEFAULT 1)''',
  '''CREATE TABLE skill_stats(
    skill TEXT PRIMARY KEY, correct_count INTEGER NOT NULL DEFAULT 0,
    wrong_count INTEGER NOT NULL DEFAULT 0, last_at INTEGER)''',
  '''CREATE TABLE skill_window(
    skill TEXT NOT NULL, at INTEGER NOT NULL, ok INTEGER NOT NULL)''',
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
    daily_limit_minutes INTEGER, parent_pin_hash TEXT NOT NULL)''',
  '''CREATE TABLE owned_items(
    item_id TEXT PRIMARY KEY, equipped INTEGER NOT NULL DEFAULT 0,
    acquired_at INTEGER)''',
  '''CREATE TABLE reward_log(key TEXT PRIMARY KEY, claimed_at INTEGER)''',
  '''CREATE TABLE daily_activity(
    date TEXT PRIMARY KEY, answers INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE daily_quest(
    date TEXT NOT NULL, quest_id TEXT NOT NULL, target INTEGER NOT NULL,
    progress INTEGER NOT NULL DEFAULT 0, extra TEXT,
    claimed INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(date, quest_id))''',
  '''CREATE TABLE streak_state(
    id INTEGER PRIMARY KEY CHECK(id = 1), current INTEGER NOT NULL DEFAULT 0,
    best INTEGER NOT NULL DEFAULT 0, last_active TEXT,
    shields INTEGER NOT NULL DEFAULT 0, run_start TEXT)''',
  '''CREATE TABLE bottle_messages(
    id TEXT PRIMARY KEY, text TEXT NOT NULL,
    coins INTEGER NOT NULL DEFAULT 0, received_at INTEGER NOT NULL,
    opened_at INTEGER, claimed INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE badges(
    badge_id TEXT PRIMARY KEY, earned_at INTEGER NOT NULL,
    seen INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE badge_counters(
    key TEXT PRIMARY KEY, value INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE minigame_stats(
    game_id TEXT PRIMARY KEY, plays INTEGER NOT NULL DEFAULT 0,
    best_score INTEGER NOT NULL DEFAULT 0, last_played TEXT)''',
  '''CREATE TABLE piggy_state(
    id INTEGER PRIMARY KEY CHECK(id = 1),
    balance INTEGER NOT NULL DEFAULT 0, last_interest_week TEXT)''',
  '''CREATE TABLE island_build(
    building_id TEXT PRIMARY KEY, level INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE companions(
    companion_id TEXT PRIMARY KEY, level INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE content_islands(
    island_id TEXT PRIMARY KEY, title TEXT NOT NULL,
    ord INTEGER NOT NULL DEFAULT 0, version INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE content_lessons(
    lesson_id TEXT PRIMARY KEY, island_id TEXT NOT NULL,
    kind TEXT NOT NULL DEFAULT 'lesson', title TEXT NOT NULL,
    ord INTEGER NOT NULL DEFAULT 0)''',
  '''CREATE TABLE content_cards(
    id TEXT PRIMARY KEY, lesson_id TEXT NOT NULL,
    ord INTEGER NOT NULL DEFAULT 0, heading TEXT NOT NULL DEFAULT '',
    body TEXT NOT NULL DEFAULT '', example TEXT, figure_json TEXT)''',
  '''CREATE TABLE content_questions(
    id TEXT PRIMARY KEY, lesson_id TEXT NOT NULL, type TEXT NOT NULL,
    difficulty INTEGER NOT NULL DEFAULT 1, prompt TEXT NOT NULL DEFAULT '',
    options_json TEXT NOT NULL DEFAULT '[]', answer TEXT NOT NULL DEFAULT '',
    hint TEXT DEFAULT '', explanation TEXT DEFAULT '', unit TEXT,
    min_app_version INTEGER NOT NULL DEFAULT 0, figure_json TEXT,
    tags_json TEXT, extra_json TEXT, calc TEXT)''',
  '''CREATE TABLE content_meta(key TEXT PRIMARY KEY, value TEXT)''',
];

Future<void> _createV16Database(String path) async {
  final db = await openDatabase(path, version: 16, onCreate: (db, v) async {
    for (final sql in _v16Schema) {
      await db.execute(sql);
    }
    await db.insert('profile', {'id': 1, 'name': 'Bé', 'coins': 777});
    await db.insert('settings', {
      'id': 1,
      'wish_item_id': 'boat_gold',
      'map_theme_id': 'sunset',
      'active_companion_id': 'dolphin',
      'parent_pin_hash': pinHash(defaultParentPin),
    });
    await db.insert('island_progress', {
      'island_id': 'on_tap_bo_sung',
      'best_stars': 3,
      'unlocked': 1,
      'unlocked_by_parent': 0,
      'completed_at': 111,
    });
    await db.insert('progress', {
      'island_id': 'on_tap_bo_sung',
      'lesson_id': 'bai_1',
      'practice_done': 1,
      'lesson_viewed': 1,
    });
    await db.insert('answer_log', {
      'question_id': 'q1',
      'correct': 1,
      'answered_at': 1000,
      'mode': 'practice',
    });
    await db.insert('review_box',
        {'question_id': 'q2', 'wrong_count': 2, 'box': 1, 'next_review_at': 5});
    await db.insert('owned_items',
        {'item_id': 'boat_gold', 'equipped': 1, 'acquired_at': 10});
    await db.insert('reward_log', {'key': 'daily:2026-12-01:combo3', 'claimed_at': 20});
    await db.insert('daily_activity', {'date': '2026-12-01', 'answers': 12});
    await db.insert('streak_state',
        {'id': 1, 'current': 5, 'best': 9, 'shields': 1, 'last_active': '2026-12-01', 'run_start': '2026-11-27'});
    await db.insert('bottle_messages', {
      'id': 'thu_1',
      'text': 'Thư của ba',
      'coins': 30,
      'received_at': 3000,
    });
    await db.insert('badges', {'badge_id': 'streak_3', 'earned_at': 40});
    await db.insert('badge_counters', {'key': 'graduated', 'value': 4});
    await db.insert('piggy_state', {'id': 1, 'balance': 250, 'last_interest_week': '2026-W48'});
    await db.insert('island_build', {'building_id': 'lighthouse', 'level': 2});
    await db.insert('companions', {'companion_id': 'dolphin', 'level': 3});
    await db.insert('minigame_stats',
        {'game_id': 'fishing', 'plays': 7, 'best_score': 5, 'last_played': '2026-12-01'});
    await db.insert('skill_stats',
        {'skill': 'phan_so', 'correct_count': 8, 'wrong_count': 2, 'last_at': 50});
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
    tempDir = await Directory.systemTemp.createTemp('profile_db_test');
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

  test('migration v16 → v17: hồ sơ đầu tiên + giữ nguyên dữ liệu cũ',
      () async {
    await _createV16Database(AppDatabase.testDatabasePath!);

    // Mở bằng AppDatabase (version 17) → onUpgrade chạy migration.
    await appDb.db;

    final profiles = await appDb.profiles();
    expect(profiles, hasLength(1));
    expect(profiles.first.id, 1);
    expect(profiles.first.name, 'Bé');
    expect(profiles.first.grade, 5);
    expect(profiles.first.gender, 'boy');

    // Xu + tiến độ cũ giữ nguyên, gán vào hồ sơ 1.
    expect(await appDb.coins(), 777);
    final progress = await appDb.allIslandProgress();
    expect(progress['on_tap_bo_sung']?.bestStars, 3);
    expect(progress['on_tap_bo_sung']?.unlocked, isTrue);
    expect(await appDb.doneLessonIds('on_tap_bo_sung'), {'bai_1'});
    expect(await appDb.answeredQuestionIds(), {'q1'});
    expect(await appDb.ownedItemIds(), {'boat_gold'});
    expect(await appDb.equippedItemIds(), {'boat_gold'});
    expect(await appDb.countRewards('daily:'), 1);
    expect(await appDb.dailyAnswers('2026-12-01'), 12);
    final streak = await appDb.streakRow();
    expect(streak?['current'], 5);
    expect(streak?['best'], 9);
    expect(await appDb.bottleIds(), {'thu_1'});
    expect(await appDb.earnedBadgeIds(), {'streak_3'});
    expect(await appDb.badgeCounter('graduated'), 4);
    expect((await appDb.piggyState()).balance, 250);
    expect((await appDb.piggyState()).lastInterestWeek, '2026-W48');
    expect(await appDb.islandBuildLevels(), {'lighthouse': 2});
    expect(await appDb.companionLevels(), {'dolphin': 3});
    final mini = await appDb.minigameStats();
    expect(mini['fishing']?.plays, 7);
    final skills = await appDb.skillStats();
    expect(skills.single.skill, 'phan_so');
    expect(skills.single.correct, 8);
    final review = await appDb.reviewEntries();
    expect(review.single.questionId, 'q2');
    expect(review.single.wrongCount, 2);

    // Cài đặt theo bé chuyển từ settings sang profile_settings.
    expect(await appDb.wishItemId(), 'boat_gold');
    expect(await appDb.mapThemeId(), 'sunset');
    expect(await appDb.activeCompanionId(), 'dolphin');
    expect(await appDb.savedActiveProfileId(), 1);
  });

  test('đổi hồ sơ: số liệu tách đúng, không lẫn nhau', () async {
    await _createV16Database(AppDatabase.testDatabasePath!);
    await appDb.db;

    final secondId = await appDb.createProfile(
      name: 'Miu',
      grade: 3,
      gender: 'girl',
    );
    expect(secondId, 2);

    // Hồ sơ mới: ví trống, chưa có đồ, đảo 1 mở sẵn.
    appDb.activeProfileId = secondId;
    expect(await appDb.coins(), 0);
    expect(await appDb.ownedItemIds(), isEmpty);
    expect(await appDb.allIslandProgress(), {
      'on_tap_bo_sung': isA<Object>(),
    });
    expect((await appDb.allIslandProgress())['on_tap_bo_sung']?.unlocked,
        isTrue);
    expect(await appDb.answeredQuestionIds(), isEmpty);

    // Ghi dữ liệu cho hồ sơ 2.
    await appDb.addCoins(50);
    await appDb.logAnswer('q9', true, 'practice');
    await appDb.grantItem('outfit_cool');
    expect(await appDb.coins(), 50);
    expect(await appDb.answeredQuestionIds(), {'q9'});

    // Khóa thưởng chống nhận lặp theo từng bé: cùng khóa, bé 2 vẫn
    // nhận được dù bé 1 đã nhận khóa đó ở DB cũ.
    expect(await appDb.claimReward('daily:2026-12-01:combo3', 10), isTrue);
    expect(await appDb.coins(), 60);

    // Quay lại hồ sơ 1: số liệu cũ nguyên vẹn, không dính dữ liệu bé 2.
    appDb.activeProfileId = 1;
    expect(await appDb.coins(), 777);
    expect(await appDb.answeredQuestionIds(), {'q1'});
    expect(await appDb.ownedItemIds(), {'boat_gold'});
    expect(await appDb.claimReward('daily:2026-12-01:combo3', 10), isFalse);
    expect(await appDb.coins(), 777);
  });

  test('resetProgress chỉ xóa hồ sơ đang chọn', () async {
    await _createV16Database(AppDatabase.testDatabasePath!);
    await appDb.db;
    final secondId =
        await appDb.createProfile(name: 'Miu', grade: 3, gender: 'girl');

    appDb.activeProfileId = secondId;
    await appDb.addCoins(99);
    await appDb.resetProgress();
    expect(await appDb.coins(), 0);
    expect((await appDb.allIslandProgress())['on_tap_bo_sung']?.unlocked,
        isTrue);

    appDb.activeProfileId = 1;
    expect(await appDb.coins(), 777);
    expect((await appDb.allIslandProgress())['on_tap_bo_sung']?.bestStars, 3);
    expect(await appDb.ownedItemIds(), {'boat_gold'});
  });

  test('xóa hồ sơ: xóa sạch dữ liệu của bé đó, không xóa được hồ sơ cuối',
      () async {
    await _createV16Database(AppDatabase.testDatabasePath!);
    await appDb.db;

    // Chỉ còn 1 hồ sơ → không xóa được.
    expect(await appDb.deleteProfile(1), isFalse);
    expect(await appDb.profiles(), hasLength(1));

    final secondId =
        await appDb.createProfile(name: 'Miu', grade: 3, gender: 'girl');
    appDb.activeProfileId = secondId;
    await appDb.addCoins(40);
    await appDb.grantItem('outfit_cool');

    expect(await appDb.deleteProfile(secondId), isTrue);
    expect(await appDb.profiles(), hasLength(1));

    // Dữ liệu của bé 2 biến mất, bé 1 nguyên vẹn.
    appDb.activeProfileId = 1;
    expect(await appDb.coins(), 777);
    expect(await appDb.ownedItemIds(), {'boat_gold'});
    final raw = await appDb.db;
    final leftovers = await raw.rawQuery(
        'SELECT COUNT(*) AS c FROM owned_items WHERE profile_id = ?',
        [secondId]);
    expect(leftovers.first['c'], 0);
    final wallet = await raw.rawQuery(
        'SELECT COUNT(*) AS c FROM profile WHERE id = ?', [secondId]);
    expect(wallet.first['c'], 0);
  });

  test('cài mới (onCreate v17): chưa có hồ sơ, tạo hồ sơ dùng được ngay',
      () async {
    // Không tạo DB v16 trước → AppDatabase tự onCreate schema v17.
    await appDb.db;
    expect(await appDb.profiles(), isEmpty);
    expect(await appDb.coins(), 0);

    final id =
        await appDb.createProfile(name: 'Bé', grade: 5, gender: 'boy');
    appDb.activeProfileId = id;
    expect(await appDb.coins(), 0);
    expect((await appDb.allIslandProgress())['on_tap_bo_sung']?.unlocked,
        isTrue);
    await appDb.addCoins(10);
    expect(await appDb.coins(), 10);
    expect(await appDb.savedActiveProfileId(), 1);
  });

  test('cài mới: dữ liệu ghi sớm cho profile_id=1 không chặn tạo hồ sơ',
      () async {
    await appDb.db;
    // Mô phỏng ensureToday chạy trước khi có hồ sơ (profile_id=1).
    await appDb.saveStreakRow(
        current: 0, best: 0, lastActive: null, shields: 0, runStart: null);
    await appDb.insertQuest('2026-12-01', 'combo3', 3, null);

    final id =
        await appDb.createProfile(name: 'Bé', grade: 5, gender: 'boy');
    expect(id, 1);
    appDb.activeProfileId = id;
    expect(await appDb.questsForDate('2026-12-01'), hasLength(1));
    expect(await appDb.streakRow(), isNotNull);
  });
}
