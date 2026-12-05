// Test DB thật (sqflite_common_ffi) cho cân bằng Châu rơi Noel (DB v23):
// - Migration v22 → v23: thêm cột win_streak + difficulty_level vào
//   minigame_stats, giữ kỷ lục cũ.
// - Đọc/ghi trạng thái độ khó theo hồ sơ đang chọn.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/game/minigame/noel_logic.dart';
import 'package:toan_lop_5/services/database_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late AppDatabase appDb;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('noel_difficulty_db_test');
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

  test('migration v22 → v23 giữ kỷ lục cũ + thêm cột độ khó', () async {
    // Dựng DB v22 tối thiểu: minigame_stats chưa có 2 cột độ khó,
    // có sẵn kỷ lục Noel của hồ sơ 1.
    final v22 = await databaseFactoryFfi.openDatabase(
      AppDatabase.testDatabasePath!,
      options: OpenDatabaseOptions(
        version: 22,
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
          await db.execute('''CREATE TABLE minigame_stats(
            profile_id INTEGER NOT NULL,
            game_id TEXT NOT NULL,
            plays INTEGER NOT NULL DEFAULT 0,
            best_score INTEGER NOT NULL DEFAULT 0,
            last_played TEXT,
            PRIMARY KEY (profile_id, game_id))''');
          await db.insert('minigame_stats', {
            'profile_id': 1,
            'game_id': noelGameId,
            'plays': 3,
            'best_score': 25,
            'last_played': '2026-12-05',
          });
        },
      ),
    );
    await v22.close();

    // Mở bằng AppDatabase (v23) → onUpgrade thêm 2 cột, mặc định 0.
    final state = await appDb.minigameDifficultyState(noelGameId);
    expect(state.streak, 0);
    expect(state.level, 0);
    // Kỷ lục cũ còn nguyên.
    final stats = await appDb.minigameStats();
    expect(stats[noelGameId]?.plays, 3);
    expect(stats[noelGameId]?.bestScore, 25);
    // Ghi/đọc trạng thái độ khó.
    await appDb.saveMinigameDifficultyState(noelGameId, 4, 2);
    final after = await appDb.minigameDifficultyState(noelGameId);
    expect(after.streak, 4);
    expect(after.level, 2);
  });

  test('cài mới (onCreate v23): chưa có dòng → (0, 0), ghi tạo dòng mới',
      () async {
    final state = await appDb.minigameDifficultyState(noelGameId);
    expect(state.streak, 0);
    expect(state.level, 0);
    await appDb.saveMinigameDifficultyState(noelGameId, 1, 0);
    final after = await appDb.minigameDifficultyState(noelGameId);
    expect(after.streak, 1);
    expect(after.level, 0);
  });

  test('trạng thái độ khó tách theo hồ sơ', () async {
    await appDb.saveMinigameDifficultyState(noelGameId, 3, 1);
    appDb.activeProfileId = 2;
    final other = await appDb.minigameDifficultyState(noelGameId);
    expect(other.streak, 0);
    expect(other.level, 0);
    await appDb.saveMinigameDifficultyState(noelGameId, 0, 4);
    appDb.activeProfileId = 1;
    final mine = await appDb.minigameDifficultyState(noelGameId);
    expect(mine.streak, 3);
    expect(mine.level, 1);
  });
}
