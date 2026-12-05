// Test DB thật (sqflite_common_ffi) cho phase event (DB v22):
// - Migration v21 → v22: thêm cột asset_pack_version, giữ dữ liệu cũ.
// - Lưu/đọc version gói asset.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/services/database_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late AppDatabase appDb;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('asset_pack_db_test');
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

  test('migration v21 → v22 giữ dữ liệu cũ + cột asset_pack_version',
      () async {
    // Dựng DB v21 tối thiểu: settings có season_json, chưa có
    // asset_pack_version; có sẵn 1 dòng settings + dữ liệu season.
    final v21 = await databaseFactoryFfi.openDatabase(
      AppDatabase.testDatabasePath!,
      options: OpenDatabaseOptions(
        version: 21,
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
            season_json TEXT)''');
          await db.insert('settings', {
            'id': 1,
            'parent_pin_hash': 'x',
            'season_json': '{"enabled":true,"id":"noel_2026"}',
          });
        },
      ),
    );
    await v21.close();

    // Mở bằng AppDatabase (v22) → onUpgrade thêm cột.
    expect(await appDb.assetPackVersion(), 0);
    // Dữ liệu cũ còn nguyên.
    expect(await appDb.seasonJson(), '{"enabled":true,"id":"noel_2026"}');
    // Lưu/đọc version gói asset.
    await appDb.saveAssetPackVersion(7);
    expect(await appDb.assetPackVersion(), 7);
  });

  test('cài mới (onCreate v22): assetPackVersion mặc định 0', () async {
    expect(await appDb.assetPackVersion(), 0);
    await appDb.saveAssetPackVersion(1);
    expect(await appDb.assetPackVersion(), 1);
  });
}
