// Test GĐ2 đợt mới: schema sự kiện thống kê, RoundTracker, hàng
// đợi sự kiện trong DB và đồng bộ /sync/events (anh chốt
// 13/12/2026, SPEC mục 5).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/models/question.dart';
import 'package:toan_lop_5/services/ceiling_logic.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/event_sync_service.dart';
import 'package:toan_lop_5/services/stats_event_logic.dart';

const _profile = EventProfile(id: 2, name: 'P', grade: 5);

void main() {
  group('schema sự kiện (hợp đồng với Soạn bài)', () {
    test('answer phẳng đủ trường', () {
      final e = buildAnswerEvent(
        profile: _profile,
        lessonId: 'ti_so_phan_tram',
        islandId: 'ti_so',
        questionId: 'ti_so_phan_tram_001',
        skill: 'ti_so',
        difficulty: 3,
        correctFirst: false,
        attempts: 2,
        hintUsed: true,
        seconds: 42,
        roundKind: 'practice',
        now: DateTime.utc(2026, 12, 13, 12),
        eventId: 'evt-1',
      );
      expect(e, {
        'event_id': 'evt-1',
        'profile_id': 2,
        'profile_name': 'P',
        'grade': 5,
        'ts': '2026-12-13T12:00:00.000Z',
        'kind': 'answer',
        'lesson_id': 'ti_so_phan_tram',
        'island_id': 'ti_so',
        'question_id': 'ti_so_phan_tram_001',
        'shown_question_id': 'ti_so_phan_tram_001',
        'skill': 'ti_so',
        'difficulty': 3,
        'correct_first': false,
        'attempts': 2,
        'hint_used': true,
        'seconds': 42,
        'round_kind': 'practice',
      });
    });

    test('round_end + ceiling_change + app_open + profile_select', () {
      final end = buildRoundEndEvent(
        profile: _profile,
        lessonId: 'ti_so_phan_tram',
        islandId: 'ti_so',
        roundKind: 'practice',
        total: 10,
        correctFirstCount: 7,
        coins: 12,
        seconds: 300,
        eventId: 'evt-2',
      );
      expect(end['kind'], 'round_end');
      expect(end['total'], 10);
      expect(end['correct_first_count'], 7);
      expect(end['coins'], 12);
      expect(end['seconds'], 300);

      final change = buildCeilingChangeEvent(
        profile: _profile,
        skill: 'ti_so',
        oldCeiling: 3,
        newCeiling: 4,
        reason: 'Đúng 7/8 câu cấp trần (88%) — nâng trần lên 4',
        eventId: 'evt-3',
      );
      expect(change['kind'], 'ceiling_change');
      expect(change['old_ceiling'], 3);
      expect(change['new_ceiling'], 4);

      expect(buildAppOpenEvent(profile: _profile)['kind'], 'app_open');
      expect(buildProfileSelectEvent(profile: _profile)['kind'],
          'profile_select');
    });

    test('uuid v4 đúng định dạng, không trùng', () {
      final re = RegExp(
          r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$');
      final ids = {for (var i = 0; i < 200; i++) newEventId()};
      expect(ids.length, 200);
      expect(ids.every(re.hasMatch), isTrue);
    });
  });

  group('RoundTracker', () {
    test('lần đầu, số lần bấm, gợi ý, thời gian', () {
      var now = DateTime(2026, 12, 13, 12);
      final tracker = RoundTracker(allowRetry: true, clock: () => now);
      tracker.questionShown(0);
      now = now.add(const Duration(seconds: 20));
      tracker.answered(0, false); // sai lần đầu → gợi ý hiện
      now = now.add(const Duration(seconds: 15));
      tracker.answered(0, true); // thử lại đúng
      final record = tracker.record(0)!;
      expect(record.correctFirst, isFalse);
      expect(record.attempts, 2);
      expect(record.hintUsed, isTrue);
      expect(record.seconds, 35);
      expect(tracker.elapsedSeconds, 35);
      expect(tracker.record(1), isNull);
    });

    test('màn không thử lại: không gợi ý, đúng lần đầu', () {
      var now = DateTime(2026, 12, 13, 12);
      final tracker = RoundTracker(allowRetry: false, clock: () => now);
      tracker.questionShown(0);
      now = now.add(const Duration(seconds: 9));
      tracker.answered(0, true);
      final record = tracker.record(0)!;
      expect(record.correctFirst, isTrue);
      expect(record.attempts, 1);
      expect(record.hintUsed, isFalse);
      expect(record.seconds, 9);
    });
  });

  group('hàng đợi sự kiện + đồng bộ (DB thật)', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    late Directory tempDir;
    late AppDatabase appDb;

    setUp(() async {
      // Chặn sync nền chạm máy 92 thật trong test.
      eventSyncBaseUrlOverride = 'http://127.0.0.1:1/sync/';
      tempDir = await Directory.systemTemp.createTemp('stats_event_test');
      AppDatabase.testDatabasePath = '${tempDir.path}/test.db';
      appDb = AppDatabase.instance;
      appDb.activeProfileId = 1;
      await appDb.db; // cài mới: onCreate tạo bảng v30
    });

    tearDown(() async {
      eventSyncBaseUrlOverride = null;
      await appDb.close();
      AppDatabase.testDatabasePath = null;
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    Map<String, dynamic> evt(String id) => buildAppOpenEvent(
          profile: const EventProfile(id: 1, name: 'P', grade: 5),
          eventId: id,
        );

    test('enqueue chống trùng, pending đúng thứ tự, delete theo id', () async {
      await appDb.enqueueEvents([evt('a'), evt('b'), evt('a')]);
      expect(await appDb.pendingEventCount(), 2);
      final pending = await appDb.pendingEvents();
      expect(pending.map((e) => e['event_id']), ['a', 'b']);
      await appDb.deleteEvents(['a']);
      expect((await appDb.pendingEvents()).single['event_id'], 'b');
    });

    test('sync gửi {events:[...]} và xóa sự kiện được xác nhận', () async {
      await appDb.enqueueEvents([evt('a'), evt('b'), evt('c')]);
      Map<String, dynamic>? sentBody;
      final client = MockClient((request) async {
        expect(request.url.path, '/sync/events');
        sentBody = jsonDecode(request.body) as Map<String, dynamic>;
        return http.Response(
          jsonEncode({
            'accepted_ids': ['a', 'b', 'c']
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      });
      final accepted = await syncEventsToServer(appDb,
          client: client, baseUrl: 'http://test/sync/');
      expect(accepted, 3);
      expect((sentBody!['events'] as List).length, 3);
      expect(await appDb.pendingEventCount(), 0);
    });

    test('sync lỗi mạng giữ nguyên hàng đợi', () async {
      await appDb.enqueueEvents([evt('a')]);
      final client = MockClient((request) async {
        throw const SocketException('offline');
      });
      final accepted = await syncEventsToServer(appDb,
          client: client, baseUrl: 'http://test/sync/');
      expect(accepted, 0);
      expect(await appDb.pendingEventCount(), 1);
    });

    test('trần kỹ năng lưu/đọc theo hồ sơ', () async {
      await appDb.saveCeilingState(
          'ti_so', const CeilingState(ceiling: 4, accCorrect: 3, accTotal: 5));
      expect(await appDb.skillCeilings(), {'ti_so': 4});
      final states = await appDb.ceilingStates();
      expect(states['ti_so']!.accCorrect, 3);
      expect(states['ti_so']!.accTotal, 5);

      appDb.activeProfileId = 2;
      expect(await appDb.skillCeilings(), isEmpty);
    });

    test('lượt luyện gần nhất lưu/đọc theo bài', () async {
      await appDb.saveLastPracticeRound('bai_1', ['q1', 'q2']);
      expect(await appDb.lastPracticeRoundIds('bai_1'), {'q1', 'q2'});
      expect(await appDb.lastPracticeRoundIds('bai_2'), isEmpty);
    });

    test('logRoundAndSync: answer + round_end + nâng trần', () async {
      // Tạo hồ sơ 1 để activeEventProfile đọc được.
      final d = await appDb.db;
      await d.insert('profiles', {
        'id': 1,
        'name': 'P',
        'grade': 5,
        'gender': 'boy',
        'created_at': 0,
      });
      // Bộ đếm sẵn 7/7, lượt này thêm 1 câu cấp trần đúng → 8/8 nâng.
      await appDb.saveCeilingState(
          'ti_so', const CeilingState(accCorrect: 7, accTotal: 7));

      final questions = [
        Question(
          id: 'q1',
          lessonId: 'ti_so_phan_tram',
          type: QuestionType.mcq,
          difficulty: 3,
          prompt: 'x',
          options: const ['1', '2', '3', '4'],
          answerRaw: '1',
          tags: const ['ti_so'],
        ),
      ];
      final tracker = RoundTracker(allowRetry: true)
        ..questionShown(0)
        ..answered(0, true);

      // Máy chủ giả lập qua hàng đợi: logRoundAndSync tự sync tới
      // địa chỉ thật nên ở test chỉ kiểm tra hàng đợi sau khi ghi
      // bằng cách chặn mạng không được — thay vào đó đọc hàng đợi
      // ngay: sync nền sẽ thất bại im lặng (không có mạng test).
      await logRoundAndSync(
        appDb,
        tracker: tracker,
        questions: questions,
        roundKind: 'practice',
        islandIdFor: (_) => 'ti_so',
        roundLessonId: 'ti_so_phan_tram',
        roundIslandId: 'ti_so',
        coins: 5,
        correctFirstCount: 1,
        updateCeilings: true,
      );

      expect((await appDb.ceilingStates())['ti_so']!.ceiling, 4);
      final pending = await appDb.pendingEvents();
      final kinds = pending.map((e) => e['kind']).toList();
      expect(kinds, containsAll(['answer', 'round_end', 'ceiling_change']));
      final answer = pending.firstWhere((e) => e['kind'] == 'answer');
      expect(answer['skill'], 'ti_so');
      expect(answer['correct_first'], isTrue);
      expect(answer['round_kind'], 'practice');
    });
  });
}
