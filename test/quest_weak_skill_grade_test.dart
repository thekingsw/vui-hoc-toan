// Nhiệm vụ ngày weak_skill phải đúng chương trình lớp của bé:
// - Q lớp 3 có dữ liệu bẩn so_thap_phan trong skill_stats thì
//   nhiệm vụ chốt theo kỹ năng yếu đúng lớp, không phải thập phân.
// - Nhiệm vụ hôm nay đã chốt sai lớp (bản cũ) thì ensureToday tự
//   sửa sang kỹ năng yếu đúng lớp.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/quest_logic.dart';
import 'package:toan_lop_5/services/quest_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late AppDatabase appDb;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('quest_grade_test');
    AppDatabase.testDatabasePath = '${tempDir.path}/test.db';
    appDb = AppDatabase.instance;
    appDb.activeProfileId = 1;
    await appDb.db;
  });

  tearDown(() async {
    await appDb.close();
    AppDatabase.testDatabasePath = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  Future<void> seedSkill(int pid, String skill, int correct, int wrong) async {
    final d = await appDb.db;
    await d.insert('skill_stats', {
      'profile_id': pid,
      'skill': skill,
      'correct_count': correct,
      'wrong_count': wrong,
      'last_at': 1000,
    });
  }

  test('Q lớp 3: nhiệm vụ weak_skill không lấy số thập phân', () async {
    final qId =
        await appDb.createProfile(name: 'Quýt', grade: 3, gender: 'girl');
    // Dữ liệu bẩn thập phân yếu nhất, kỹ năng đúng lớp yếu nhì.
    await seedSkill(qId, 'so_sanh_so_thap_phan', 0, 9);
    await seedSkill(qId, 'so_tu_nhien', 1, 5);
    appDb.activeProfileId = qId;

    await QuestService(appDb).ensureToday();
    final quests = await QuestService(appDb).todayQuests();
    final weak = quests.where((q) => q.id == 'weak_skill');
    expect(weak, hasLength(1));
    expect(weak.single.extra, 'so_tu_nhien');
  });

  test('nhiệm vụ đã chốt sai lớp thì ensureToday tự sửa', () async {
    final qId =
        await appDb.createProfile(name: 'Quýt', grade: 3, gender: 'girl');
    await seedSkill(qId, 'so_tu_nhien', 1, 5);
    appDb.activeProfileId = qId;
    final today = todayString(DateTime.now());
    await appDb.insertQuest(today, 'weak_skill', 5, 'so_thap_phan');

    await QuestService(appDb).ensureToday();
    final quests = await QuestService(appDb).todayQuests();
    expect(quests.single.extra, 'so_tu_nhien');
    expect(quests.single.progress, 0);
  });
}
