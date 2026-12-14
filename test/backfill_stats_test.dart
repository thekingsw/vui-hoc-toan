// Test backfill thống kê cũ lên Soạn bài (anh duyệt 14/12/2026):
// chụp skill_stats/daily_activity/tiến độ thành sự kiện
// backfill_* đúng một lần mỗi hồ sơ, event_id xác định.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/event_sync_service.dart';
import 'package:toan_lop_5/services/stats_event_logic.dart';

void main() {
  group('event_id backfill xác định', () {
    test('cùng khóa ra cùng id, khác khóa khác id, không quá 64 ký tự', () {
      final a = backfillEventId(2, 'backfill_skill', 'ti_so');
      expect(a, backfillEventId(2, 'backfill_skill', 'ti_so'));
      expect(a, isNot(backfillEventId(2, 'backfill_skill', 'phan_so')));
      expect(a, isNot(backfillEventId(3, 'backfill_skill', 'ti_so')));
      expect(
          backfillEventId(2, 'backfill_progress',
                  'dao_that_dai|bai_hoc_that_dai_voi_ma_dai')
              .length,
          lessThanOrEqualTo(64));
    });

    test('builder đủ trường + captured_at = ts', () {
      final captured = DateTime.utc(2026, 12, 14, 2);
      final e = buildBackfillSkillEvent(
        profile: const EventProfile(id: 2, name: 'P', grade: 5),
        skill: 'ti_so',
        correct: 30,
        wrong: 10,
        capturedAt: captured,
      );
      expect(e['kind'], 'backfill_skill');
      expect(e['correct'], 30);
      expect(e['wrong'], 10);
      expect(e['ts'], '2026-12-14T02:00:00.000Z');
      expect(e['captured_at'], e['ts']);
    });
  });

  group('ensureStatsBackfill (DB thật)', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    late Directory tempDir;
    late AppDatabase appDb;

    setUp(() async {
      eventSyncBaseUrlOverride = 'http://127.0.0.1:1/sync/';
      tempDir = await Directory.systemTemp.createTemp('backfill_stats_test');
      AppDatabase.testDatabasePath = '${tempDir.path}/test.db';
      appDb = AppDatabase.instance;
      appDb.activeProfileId = 1;
      final d = await appDb.db;
      // Cài mới chưa có hồ sơ (bé tạo ở màn chọn hồ sơ): seed một bé.
      await d.insert('profiles', {
        'id': 1,
        'name': 'P',
        'grade': 5,
        'gender': 'boy',
        'created_at': 1765000000000,
      });
    });

    tearDown(() async {
      eventSyncBaseUrlOverride = null;
      await appDb.close();
      AppDatabase.testDatabasePath = null;
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('hồ sơ rỗng: không gửi gì nhưng vẫn đặt cờ', () async {
      expect(await ensureStatsBackfill(appDb), 0);
      expect(await appDb.pendingEventCount(), 0);
      final profiles = await appDb.profiles();
      expect(profiles, isNotEmpty);
      for (final p in profiles) {
        expect(await appDb.statsBackfillQueued(p.id), isTrue);
      }
    });

    test('chụp đúng số dòng, chỉ một lần', () async {
      final profile = (await appDb.profiles()).first;
      final d = await appDb.db;
      await d.insert('skill_stats', {
        'profile_id': profile.id,
        'skill': 'ti_so',
        'correct_count': 30,
        'wrong_count': 10,
        'last_at': 1765000000000,
      });
      await d.insert('skill_stats', {
        'profile_id': profile.id,
        'skill': 'phan_so',
        'correct_count': 5,
        'wrong_count': 0,
        'last_at': 1765000000000,
      });
      await d.insert('daily_activity', {
        'profile_id': profile.id,
        'date': '2026-12-10',
        'answers': 20,
      });
      await d.insert('daily_activity', {
        'profile_id': profile.id,
        'date': '2026-12-11',
        'answers': 0,
      });
      await d.insert('island_progress', {
        'profile_id': profile.id,
        'island_id': 'ti_so',
        'best_stars': 2,
        'unlocked': 1,
        'last_played': 1765000000000,
      });
      await d.insert('progress', {
        'profile_id': profile.id,
        'island_id': 'ti_so',
        'lesson_id': 'ti_so_phan_tram',
        'practice_done': 1,
        'last_played': 1765000000000,
      });
      await d.insert('progress', {
        'profile_id': profile.id,
        'island_id': 'ti_so',
        'lesson_id': 'ti_le_ban_do',
        'practice_done': 0,
        'last_played': 1765000000000,
      });
      // Đảo có sao nhưng không có bài hoàn thành: vẫn giữ sao.
      await d.insert('island_progress', {
        'profile_id': profile.id,
        'island_id': 'the_tich',
        'best_stars': 3,
        'unlocked': 1,
        'completed_at': 1765000000000,
      });

      final captured = DateTime.utc(2026, 12, 14, 2);
      // 2 kỹ năng + 1 ngày (ngày 0 câu bị bỏ) + 2 tiến độ.
      expect(await ensureStatsBackfill(appDb, now: captured), 5);
      final pending = await appDb.pendingEvents();
      expect(pending, hasLength(5));
      final byKind = <String, List<Map<String, dynamic>>>{};
      for (final e in pending) {
        byKind.putIfAbsent(e['kind'] as String, () => []).add(e);
        expect(e['captured_at'], '2026-12-14T02:00:00.000Z');
        expect(e['profile_id'], profile.id);
      }
      expect(byKind['backfill_skill'], hasLength(2));
      expect(byKind['backfill_day']!.single['answers'], 20);
      final progress = byKind['backfill_progress']!;
      expect(progress, hasLength(2));
      final lesson =
          progress.firstWhere((e) => e['lesson_id'] == 'ti_so_phan_tram');
      expect(lesson['practice_done'], isTrue);
      expect(lesson['best_stars'], 2);
      expect(lesson['last_played'], isNotNull);
      final islandOnly = progress.firstWhere((e) => e['lesson_id'] == '');
      expect(islandOnly['island_id'], 'the_tich');
      expect(islandOnly['best_stars'], 3);

      // Lần hai: cờ đã đặt, không xếp thêm.
      expect(await ensureStatsBackfill(appDb, now: captured), 0);
      expect(await appDb.pendingEventCount(), 5);
    });
  });
}
