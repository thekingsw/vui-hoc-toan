// Test DB thật (sqflite_common_ffi) — kỹ năng theo lớp của hồ sơ:
// - skillStats() chỉ trả kỹ năng là tag đầu của câu thuộc đảo có
//   grade = lớp của hồ sơ đang chọn (dữ liệu bẩn lớp khác bị lọc
//   khi đọc, không xóa khỏi DB).
// - bumpCompareDecimalWrong() chỉ ghi cho hồ sơ lớp 5.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/services/database_service.dart';

Future<void> _seedContent(AppDatabase appDb) async {
  final d = await appDb.db;
  await d.insert('content_islands', {
    'island_id': 'lop3_on_tap_bo_sung',
    'title': 'Đảo Ôn Tập',
    'ord': 1,
    'version': 1,
    'grade': 3,
  });
  await d.insert('content_islands', {
    'island_id': 'on_tap_bo_sung',
    'title': 'Ôn tập bổ sung',
    'ord': 1,
    'version': 1,
    'grade': 5,
  });
  await d.insert('content_lessons', {
    'lesson_id': 'bai_lop3_1',
    'island_id': 'lop3_on_tap_bo_sung',
    'kind': 'lesson',
    'title': 'Bài lớp 3',
    'ord': 1,
  });
  await d.insert('content_lessons', {
    'lesson_id': 'bai_lop5_1',
    'island_id': 'on_tap_bo_sung',
    'kind': 'lesson',
    'title': 'Bài lớp 5',
    'ord': 1,
  });
  await d.insert('content_questions', {
    'id': 'q_lop3_tu_nhien',
    'lesson_id': 'bai_lop3_1',
    'type': 'mcq',
    'tags_json': '["so_tu_nhien"]',
  });
  // so_tu_nhien là kỹ năng chung: có câu ở cả lớp 3 lẫn lớp 5.
  await d.insert('content_questions', {
    'id': 'q_lop5_tu_nhien',
    'lesson_id': 'bai_lop5_1',
    'type': 'mcq',
    'tags_json': '["so_tu_nhien"]',
  });
  await d.insert('content_questions', {
    'id': 'q_lop5_thap_phan',
    'lesson_id': 'bai_lop5_1',
    'type': 'mcq',
    'tags_json': '["so_sanh_so_thap_phan", "so_thap_phan"]',
  });
}

Future<void> _seedSkill(
  AppDatabase appDb,
  int profileId,
  String skill, {
  int correct = 1,
  int wrong = 5,
}) async {
  final d = await appDb.db;
  await d.insert('skill_stats', {
    'profile_id': profileId,
    'skill': skill,
    'correct_count': correct,
    'wrong_count': wrong,
    'last_at': 1000,
  });
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late AppDatabase appDb;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('skill_grade_filter_test');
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

  test('skillStats lọc kỹ năng theo lớp của hồ sơ', () async {
    await appDb.db;
    await _seedContent(appDb);
    final lop3Id =
        await appDb.createProfile(name: 'Quýt', grade: 3, gender: 'girl');
    final lop5Id =
        await appDb.createProfile(name: 'P', grade: 5, gender: 'boy');

    // Cả hai hồ sơ đều có 2 dòng skill_stats (dòng so_sanh_so_thap_phan
    // trong hồ sơ lớp 3 là dữ liệu bẩn lọt từ mini game). Từ 1.27.10
    // skillStats() gộp mọi biến thể tag về 13 kỹ năng chuẩn rồi mới
    // lọc theo lớp, nên tag thô so_sanh_so_thap_phan đọc ra là
    // so_thap_phan (kỹ năng lớp 5, bị lọc khỏi hồ sơ lớp 3).
    for (final pid in [lop3Id, lop5Id]) {
      await _seedSkill(appDb, pid, 'so_tu_nhien');
      await _seedSkill(appDb, pid, 'so_sanh_so_thap_phan');
    }

    appDb.activeProfileId = lop3Id;
    final lop3Skills = await appDb.skillStats();
    expect(lop3Skills.map((s) => s.skill).toSet(), {'so_tu_nhien'});

    appDb.activeProfileId = lop5Id;
    final lop5Skills = await appDb.skillStats();
    expect(lop5Skills.map((s) => s.skill).toSet(),
        {'so_tu_nhien', 'so_thap_phan'});

    // Lọc khi đọc, không xóa dữ liệu: dòng bẩn vẫn còn trong DB.
    final d = await appDb.db;
    final raw = await d.query('skill_stats',
        where: 'profile_id = ?', whereArgs: [lop3Id]);
    expect(raw, hasLength(2));
  });

  test('bumpCompareDecimalWrong chỉ ghi cho hồ sơ lớp 5', () async {
    await appDb.db;
    await _seedContent(appDb);
    final lop3Id =
        await appDb.createProfile(name: 'Quýt', grade: 3, gender: 'girl');
    final lop5Id =
        await appDb.createProfile(name: 'P', grade: 5, gender: 'boy');

    appDb.activeProfileId = lop3Id;
    await appDb.bumpCompareDecimalWrong();
    expect(await appDb.skillStats(), isEmpty);

    appDb.activeProfileId = lop5Id;
    await appDb.bumpCompareDecimalWrong();
    var skills = await appDb.skillStats();
    // Từ 1.27.10 _bumpSkillWrong ghi kỹ năng chuẩn (gộp tag thô
    // so_sanh_so_thap_phan về so_thap_phan).
    expect(skills.single.skill, 'so_thap_phan');
    expect(skills.single.wrong, 1);
    expect(skills.single.correct, 0);

    await appDb.bumpCompareDecimalWrong();
    skills = await appDb.skillStats();
    expect(skills.single.wrong, 2);
  });

  test('bumpCompareNaturalWrong chỉ ghi so_tu_nhien cho hồ sơ lớp 3',
      () async {
    await appDb.db;
    await _seedContent(appDb);
    final lop3Id =
        await appDb.createProfile(name: 'Quýt', grade: 3, gender: 'girl');
    final lop5Id =
        await appDb.createProfile(name: 'P', grade: 5, gender: 'boy');

    // Hồ sơ lớp 5 gọi bump tự nhiên: không ghi gì.
    appDb.activeProfileId = lop5Id;
    await appDb.bumpCompareNaturalWrong();
    expect(await appDb.skillStats(), isEmpty);

    // Hồ sơ lớp 3: ghi so_tu_nhien, không sinh kỹ năng thập phân.
    appDb.activeProfileId = lop3Id;
    await appDb.bumpCompareNaturalWrong();
    var skills = await appDb.skillStats();
    expect(skills.single.skill, 'so_tu_nhien');
    expect(skills.single.wrong, 1);
    expect(skills.single.correct, 0);

    await appDb.bumpCompareNaturalWrong();
    skills = await appDb.skillStats();
    expect(skills.single.skill, 'so_tu_nhien');
    expect(skills.single.wrong, 2);

    // Dòng thô trong DB cũng chỉ có so_tu_nhien.
    final d = await appDb.db;
    final raw = await d.query('skill_stats',
        where: 'profile_id = ?', whereArgs: [lop3Id]);
    expect(raw.map((r) => r['skill']).toSet(), {'so_tu_nhien'});
  });

  test('chưa tải nội dung lớp này: vẫn lọc theo bảng kỹ năng của lớp',
      () async {
    // Vụ Q lớp 3 bị giao nhiệm vụ «Số thập phân» 09/12/2026: bản
    // cũ chưa tải nội dung thì trả nguyên không lọc, kỹ năng bẩn
    // lọt vào nhiệm vụ weak_skill.
    await appDb.db;
    final lop3Id =
        await appDb.createProfile(name: 'Quýt', grade: 3, gender: 'girl');
    await _seedSkill(appDb, lop3Id, 'phan_so', correct: 8, wrong: 2);
    await _seedSkill(appDb, lop3Id, 'so_sanh_so_thap_phan',
        correct: 0, wrong: 9);

    appDb.activeProfileId = lop3Id;
    final skills = await appDb.skillStats();
    expect(skills.single.skill, 'phan_so');
    expect(skills.single.correct, 8);
  });
}
