// Test DB thật (sqflite_common_ffi) cho Đợt 4 bước 2 — lớp của đảo:
// - Migration v17 → v18: cột grade thêm vào content_islands, đảo cũ
//   mặc định lớp 5, không mất nội dung đã tải.
// - replaceIsland lưu đúng lớp (tham số manifest / trường trong file
//   / mặc định 5), loadIsland đọc lại đúng lớp, islandGrades đúng.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/services/content_store.dart';
import 'package:toan_lop_5/services/database_service.dart';

/// Tạo DB v17 tối thiểu: chỉ bảng content_islands theo schema cũ
/// (chưa có cột grade) + 1 đảo đã tải từ trước.
Future<void> _createV17Database(String path) async {
  final db = await openDatabase(path, version: 17,
      onCreate: (db, v) async {
    await db.execute('''
      CREATE TABLE content_islands(
        island_id TEXT PRIMARY KEY, title TEXT NOT NULL,
        ord INTEGER NOT NULL DEFAULT 0, version INTEGER NOT NULL DEFAULT 0)''');
    await db.insert('content_islands', {
      'island_id': 'on_tap_bo_sung',
      'title': 'Ôn tập bổ sung',
      'ord': 1,
      'version': 7,
    });
  });
  await db.close();
}

Map<String, dynamic> _islandJson(String id, {int? grade}) => {
      'island_id': id,
      'title': 'Đảo $id',
      'order': 1,
      if (grade != null) 'grade': grade,
      'lessons': <dynamic>[],
      'questions': <dynamic>[],
    };

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late AppDatabase appDb;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('content_grade_db_test');
    AppDatabase.testDatabasePath = '${tempDir.path}/test.db';
    appDb = AppDatabase.instance;
  });

  tearDown(() async {
    await appDb.close();
    AppDatabase.testDatabasePath = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('migration v17 → v18: đảo cũ mặc định lớp 5, giữ nguyên bản ghi',
      () async {
    await _createV17Database(AppDatabase.testDatabasePath!);

    // Mở bằng AppDatabase (version 18) → onUpgrade thêm cột grade.
    final db = await appDb.db;
    final cols = await db.rawQuery('PRAGMA table_info(content_islands)');
    expect(cols.any((c) => c['name'] == 'grade'), isTrue);

    final store = ContentStore(appDb);
    expect(await store.islandGrades(), {'on_tap_bo_sung': 5});
    expect(await store.islandVersions(), {'on_tap_bo_sung': 7});
  });

  test('cài mới v18: replaceIsland lưu đúng lớp theo từng nguồn', () async {
    final store = ContentStore(appDb);

    // Lớp theo tham số (manifest).
    await store.replaceIsland(_islandJson('lop3_a'), 1,
        appBuild: 1 << 30, grade: 3);
    // Lớp theo trường trong file đảo.
    await store.replaceIsland(_islandJson('lop4_a', grade: 4), 1,
        appBuild: 1 << 30);
    // Không có thông tin lớp → mặc định 5.
    await store.replaceIsland(_islandJson('lop5_a'), 1,
        appBuild: 1 << 30);

    expect(await store.islandGrades(),
        {'lop3_a': 3, 'lop4_a': 4, 'lop5_a': 5});

    // loadIsland đọc lại đúng lớp.
    expect((await store.loadIsland('lop3_a'))?.grade, 3);
    expect((await store.loadIsland('lop4_a'))?.grade, 4);
    expect((await store.loadIsland('lop5_a'))?.grade, 5);
  });

  test('cập nhật đảo giữ lớp mới theo manifest', () async {
    final store = ContentStore(appDb);
    await store.replaceIsland(_islandJson('dao_x'), 1,
        appBuild: 1 << 30, grade: 5);
    await store.replaceIsland(_islandJson('dao_x'), 2,
        appBuild: 1 << 30, grade: 3);
    expect(await store.islandGrades(), {'dao_x': 3});
    expect(await store.islandVersions(), {'dao_x': 2});
  });
}
