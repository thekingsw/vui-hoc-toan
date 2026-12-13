import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../models/question.dart';
import 'ceiling_logic.dart';
import 'data_update_service.dart' show contentBaseUrl;
import 'database_service.dart';
import 'stats_event_logic.dart';

/// Đồng bộ sự kiện thống kê lên Soạn bài (máy 92) qua /sync/events
/// — cùng kênh với sync hồ sơ F3. Máy chủ chống trùng theo
/// event_id và trả {accepted_ids: [...]}; app xóa các sự kiện đã
/// được xác nhận khỏi hàng đợi. Mất mạng thì im lặng, lần mở app /
/// chọn hồ sơ / kết thúc lượt sau sẽ thử lại.

/// Số sự kiện tối đa mỗi lần gửi.
const int eventSyncBatchSize = 200;

/// Chỉ dùng trong test: ghi đè địa chỉ máy chủ đồng bộ sự kiện.
String? eventSyncBaseUrlOverride;

/// Hồ sơ đang chọn dưới dạng gắn vào sự kiện; null khi chưa có hồ sơ.
Future<EventProfile?> activeEventProfile(AppDatabase db) async {
  final profile = await db.profileById(db.activeProfileId);
  if (profile == null) return null;
  return EventProfile(id: profile.id, name: profile.name, grade: profile.grade);
}

/// Ghi sự kiện vào hàng đợi rồi thử đồng bộ ngay (không chặn UI).
Future<void> logEventsAndSync(
  AppDatabase db,
  List<Map<String, dynamic>> events,
) async {
  await db.enqueueEvents(events);
  unawaited(syncEventsToServer(db));
}

/// Gửi toàn bộ hàng đợi theo lô [eventSyncBatchSize] cho tới khi
/// hết hoặc gặp lỗi. Trả số sự kiện đã được máy chủ xác nhận.
Future<int> syncEventsToServer(
  AppDatabase db, {
  http.Client? client,
  String? baseUrl,
}) async {
  var acceptedTotal = 0;
  try {
    while (true) {
      final batch = await db.pendingEvents(limit: eventSyncBatchSize);
      if (batch.isEmpty) break;
      final uri = Uri.parse(
          '${baseUrl ?? eventSyncBaseUrlOverride ?? contentBaseUrl}events');
      const headers = {
        'User-Agent': 'toan-lop-5-app',
        'Content-Type': 'application/json',
      };
      final body = jsonEncode({'events': batch});
      final response = client != null
          ? await client
              .post(uri, headers: headers, body: body)
              .timeout(const Duration(seconds: 10))
          : await http
              .post(uri, headers: headers, body: body)
              .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) break;
      final decoded = jsonDecode(response.body);
      final accepted = decoded is Map ? decoded['accepted_ids'] : null;
      if (accepted is! List || accepted.isEmpty) break;
      final ids = accepted.map((e) => '$e').toList();
      await db.deleteEvents(ids);
      acceptedTotal += ids.length;
      // Máy chủ nhận ít hơn số gửi (sự kiện lỗi bị giữ lại): dừng
      // để tránh vòng lặp gửi lại cùng một lô.
      if (ids.length < batch.length) break;
    }
  } catch (_) {
    // Mất mạng / máy chủ chưa có endpoint: giữ hàng đợi, thử lại sau.
  }
  return acceptedTotal;
}

/// Ghi sự kiện của một lượt chơi vừa kết thúc: từng câu đã trả lời
/// (answer) + tổng kết lượt (round_end), rồi thử đồng bộ ngay.
/// Câu bị bỏ qua bằng công tắc phụ huynh không có trong tracker
/// nên không sinh sự kiện.
///
/// [updateCeilings] = true cho lượt Luyện tập: cộng kết quả lần
/// đầu của câu cấp trần vào bộ đếm từng kỹ năng, xét nâng/hạ trần
/// và ghi sự kiện ceiling_change khi trần đổi.
Future<void> logRoundAndSync(
  AppDatabase db, {
  required RoundTracker tracker,
  required List<Question> questions,
  required String roundKind,
  required String Function(Question) islandIdFor,
  required String roundLessonId,
  required String roundIslandId,
  required int coins,
  required int correctFirstCount,
  bool updateCeilings = false,
}) async {
  final profile = await activeEventProfile(db);
  if (profile == null) return;
  final events = <Map<String, dynamic>>[];
  for (var i = 0; i < questions.length; i++) {
    final record = tracker.record(i);
    if (record == null) continue;
    final q = questions[i];
    events.add(buildAnswerEvent(
      profile: profile,
      lessonId: q.lessonId,
      islandId: islandIdFor(q),
      questionId: q.id,
      skill: skillOfQuestion(q) ?? '',
      difficulty: q.difficulty,
      correctFirst: record.correctFirst,
      attempts: record.attempts,
      hintUsed: record.hintUsed,
      seconds: record.seconds,
      roundKind: roundKind,
    ));
  }
  events.add(buildRoundEndEvent(
    profile: profile,
    lessonId: roundLessonId,
    islandId: roundIslandId,
    roundKind: roundKind,
    total: questions.length,
    correctFirstCount: correctFirstCount,
    coins: coins,
    seconds: tracker.elapsedSeconds,
  ));

  if (updateCeilings) {
    final states = await db.ceilingStates();
    final bySkill = <String, List<bool>>{};
    for (var i = 0; i < questions.length; i++) {
      final record = tracker.record(i);
      if (record == null) continue;
      final q = questions[i];
      final skill = skillOfQuestion(q);
      if (skill == null) continue;
      final ceiling = states[skill]?.ceiling ?? defaultCeiling;
      if (q.difficulty == ceiling) {
        bySkill.putIfAbsent(skill, () => []).add(record.correctFirst);
      }
    }
    for (final e in bySkill.entries) {
      final before = states[e.key] ?? const CeilingState();
      final update = applyCeilingResults(before, e.value);
      await db.saveCeilingState(e.key, update.state);
      if (update.changed) {
        events.add(buildCeilingChangeEvent(
          profile: profile,
          skill: e.key,
          oldCeiling: before.ceiling,
          newCeiling: update.state.ceiling,
          reason: update.reason,
        ));
      }
    }
  }

  await logEventsAndSync(db, events);
}
