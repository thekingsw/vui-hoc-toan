// Test DB thật (sqflite_common_ffi) cho cơ chế chuỗi ngày mới
// (anh chốt 2026-12-05, DB v24):
// - Migration v23 → v24: thêm cột cycle vào streak_state, giữ
//   nguyên current/best đã tích lũy, chu kỳ bắt đầu 0.
// - Ngày chỉ tính khi hoàn thành 1 lượt Luyện tập (onPracticeDone),
//   mỗi ngày tối đa 1; trả lời câu hỏi (onAnswer) không tính ngày.
// - Đạt mốc 30 nhận thưởng xong → chu kỳ mới (current/best về 0).
// - Mốc đã nhận theo khóa tháng cũ coi như đã nhận trong chu kỳ
//   đầu, không nhận trùng; chu kỳ mới nhận lại được.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/quest_logic.dart';
import 'package:toan_lop_5/services/quest_service.dart';

String _yesterday() =>
    todayString(DateTime.now().subtract(const Duration(days: 1)));

Future<void> _createV23(String path) async {
  final v23 = await databaseFactoryFfi.openDatabase(
    path,
    options: OpenDatabaseOptions(
      version: 23,
      onCreate: (db, _) async {
        await db.execute('''CREATE TABLE settings(
          id INTEGER PRIMARY KEY, sound_on INTEGER NOT NULL DEFAULT 1,
          reduce_effects INTEGER NOT NULL DEFAULT 0,
          music_enabled INTEGER NOT NULL DEFAULT 1,
          haptics_enabled INTEGER NOT NULL DEFAULT 1,
          allow_skip_question INTEGER NOT NULL DEFAULT 0,
          minigame_timer INTEGER NOT NULL DEFAULT 0,
          wish_item_id TEXT, map_theme_id TEXT,
          active_companion_id TEXT, daily_limit_minutes INTEGER,
          parent_pin_hash TEXT NOT NULL,
          active_profile_id INTEGER NOT NULL DEFAULT 1,
          season_json TEXT,
          asset_pack_version INTEGER NOT NULL DEFAULT 0)''');
        await db.insert('settings', {'id': 1, 'parent_pin_hash': 'x'});
        await db.execute('''CREATE TABLE profile(
          id INTEGER PRIMARY KEY, name TEXT,
          coins INTEGER NOT NULL DEFAULT 0,
          xp INTEGER NOT NULL DEFAULT 0,
          streak_days INTEGER NOT NULL DEFAULT 0,
          last_active_date TEXT, mascot_skin TEXT,
          unlocked_items TEXT)''');
        await db.insert('profile', {'id': 1, 'name': 'Bé', 'coins': 100});
        // streak_state v23: chưa có cột cycle.
        await db.execute('''CREATE TABLE streak_state(
          profile_id INTEGER PRIMARY KEY,
          current INTEGER NOT NULL DEFAULT 0,
          best INTEGER NOT NULL DEFAULT 0,
          last_active TEXT,
          shields INTEGER NOT NULL DEFAULT 0,
          run_start TEXT,
          month TEXT,
          missed_days INTEGER NOT NULL DEFAULT 0)''');
        await db.execute('''CREATE TABLE reward_log(
          profile_id INTEGER NOT NULL DEFAULT 1,
          key TEXT NOT NULL,
          claimed_at INTEGER,
          PRIMARY KEY(profile_id, key))''');
        await db.execute('''CREATE TABLE daily_activity(
          profile_id INTEGER NOT NULL,
          date TEXT NOT NULL,
          answers INTEGER NOT NULL DEFAULT 0,
          PRIMARY KEY(profile_id, date))''');
        await db.execute('''CREATE TABLE daily_quest(
          profile_id INTEGER NOT NULL,
          date TEXT NOT NULL,
          quest_id TEXT NOT NULL,
          target INTEGER NOT NULL,
          progress INTEGER NOT NULL DEFAULT 0,
          extra TEXT,
          claimed INTEGER NOT NULL DEFAULT 0,
          PRIMARY KEY(profile_id, date, quest_id))''');
      },
    ),
  );
  await v23.close();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late AppDatabase appDb;
  late QuestService quest;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('streak_cycle_db_test');
    AppDatabase.testDatabasePath = '${tempDir.path}/test.db';
    await _createV23(AppDatabase.testDatabasePath!);
    appDb = AppDatabase.instance;
    appDb.activeProfileId = 1;
    quest = QuestService(appDb);
  });

  tearDown(() async {
    await appDb.close();
    AppDatabase.testDatabasePath = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> seedStreak({
    required int current,
    int best = 0,
    int cycle = 0,
    String? lastActive,
  }) =>
      appDb.saveStreakRow(
        current: current,
        best: best,
        lastActive: lastActive,
        shields: 0,
        runStart: null,
        cycle: cycle,
      );

  test('migration v23 → v24: thêm cycle, giữ current/best cũ', () async {
    final d = await appDb.db;
    await d.insert('streak_state', {
      'profile_id': 1,
      'current': 12,
      'best': 12,
      'last_active': '2026-12-01',
      'run_start': '2026-11-20',
      'month': '2026-12',
      'missed_days': 2,
    });
    final state = await quest.streakState();
    expect(state.current, 12);
    expect(state.best, 12);
    expect(state.cycle, 0);
    expect(state.lastActive, '2026-12-01');
  });

  test('onPracticeDone tính 1 ngày, gọi lần 2 cùng ngày không cộng nữa',
      () async {
    await seedStreak(current: 5, best: 5, lastActive: _yesterday());
    await quest.onPracticeDone();
    var state = await quest.streakState();
    expect(state.current, 6);
    expect(state.best, 6);
    await quest.onPracticeDone();
    state = await quest.streakState();
    expect(state.current, 6);
  });

  test('onAnswer không tính ngày chuỗi (bỏ điều kiện ≥5 câu)', () async {
    await seedStreak(current: 5, best: 5, lastActive: _yesterday());
    for (var i = 0; i < 6; i++) {
      await quest.onAnswer(ok: true, comboAfter: i, skill: null, mode: 'practice');
    }
    final state = await quest.streakState();
    expect(state.current, 5);
    expect(state.lastActive, _yesterday());
  });

  test('đạt mốc 30: nhận 200 xu rồi reset chu kỳ', () async {
    await seedStreak(current: 29, best: 29, lastActive: _yesterday());
    final coinsBefore = await appDb.coins();
    await quest.onPracticeDone();
    expect(await appDb.coins(), coinsBefore + 200);
    expect(await appDb.countRewards('streak:c0:m30'), 1);
    expect(quest.consumeMilestone(), 30);
    final state = await quest.streakState();
    expect(state.current, 0);
    expect(state.best, 0);
    expect(state.cycle, 1);
  });

  test('mốc đã nhận theo khóa tháng cũ: không nhận trùng ở chu kỳ đầu',
      () async {
    final d = await appDb.db;
    await d.insert('reward_log', {
      'profile_id': 1,
      'key': 'streak:m3:2026-11',
      'claimed_at': 0,
    });
    await seedStreak(current: 2, best: 2, lastActive: _yesterday());
    final coinsBefore = await appDb.coins();
    await quest.onPracticeDone();
    final state = await quest.streakState();
    expect(state.current, 3);
    expect(await appDb.coins(), coinsBefore);
    expect(await appDb.countRewards('streak:c0:m3'), 0);
    expect(quest.consumeMilestone(), isNull);
  });

  test('chu kỳ mới nhận lại được mốc đã nhận ở chu kỳ trước', () async {
    await seedStreak(current: 29, best: 29, lastActive: _yesterday());
    await quest.onPracticeDone(); // chạm 30 → reset sang chu kỳ 1.
    expect((await quest.streakState()).cycle, 1);

    await seedStreak(
        current: 2, best: 2, cycle: 1, lastActive: _yesterday());
    final coinsBefore = await appDb.coins();
    await quest.onPracticeDone();
    expect(await appDb.coins(), coinsBefore + 20);
    expect(await appDb.countRewards('streak:c1:m3'), 1);
    expect(quest.consumeMilestone(), 3);
  });
}
