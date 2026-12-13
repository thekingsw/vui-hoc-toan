import 'dart:math';

/// Log sự kiện thống kê đồng bộ lên Soạn bài (GĐ2 đợt mới, anh
/// chốt 13/12/2026 — SPEC mục 5). Schema là hợp đồng với phía
/// Soạn bài: mỗi sự kiện là một object phẳng, không lồng nhau.
///
/// {event_id, profile_id, profile_name, grade, ts, kind, ...}
/// - answer: lesson_id, island_id, question_id, skill, difficulty,
///   correct_first, attempts, hint_used, seconds, round_kind
/// - round_end: lesson_id, island_id, round_kind, total,
///   correct_first_count, coins, seconds
/// - ceiling_change: skill, old_ceiling, new_ceiling, reason
/// - app_open / profile_select: chỉ trường chung.

/// UUID v4 tự sinh bằng Random.secure — không thêm dependency.
String newEventId([Random? random]) {
  final rng = random ?? Random.secure();
  final bytes = List<int>.generate(16, (_) => rng.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40; // version 4
  bytes[8] = (bytes[8] & 0x3f) | 0x80; // variant RFC 4122
  String hex(int start, int end) => bytes
      .sublist(start, end)
      .map((b) => b.toRadixString(16).padLeft(2, '0'))
      .join();
  return '${hex(0, 4)}-${hex(4, 6)}-${hex(6, 8)}-${hex(8, 10)}-${hex(10, 16)}';
}

/// Thông tin hồ sơ gắn vào mọi sự kiện.
class EventProfile {
  const EventProfile({
    required this.id,
    required this.name,
    required this.grade,
  });

  final int id;
  final String name;
  final int grade;
}

Map<String, dynamic> _baseEvent(
  String kind,
  EventProfile profile, {
  DateTime? now,
  String? eventId,
}) {
  return {
    'event_id': eventId ?? newEventId(),
    'profile_id': profile.id,
    'profile_name': profile.name,
    'grade': profile.grade,
    'ts': (now ?? DateTime.now()).toUtc().toIso8601String(),
    'kind': kind,
  };
}

Map<String, dynamic> buildAnswerEvent({
  required EventProfile profile,
  required String lessonId,
  required String islandId,
  required String questionId,
  required String skill,
  required int difficulty,
  required bool correctFirst,
  required int attempts,
  required bool hintUsed,
  required int seconds,
  required String roundKind,
  DateTime? now,
  String? eventId,
}) {
  return {
    ..._baseEvent('answer', profile, now: now, eventId: eventId),
    'lesson_id': lessonId,
    'island_id': islandId,
    'question_id': questionId,
    'skill': skill,
    'difficulty': difficulty,
    'correct_first': correctFirst,
    'attempts': attempts,
    'hint_used': hintUsed,
    'seconds': seconds,
    'round_kind': roundKind,
  };
}

Map<String, dynamic> buildRoundEndEvent({
  required EventProfile profile,
  required String lessonId,
  required String islandId,
  required String roundKind,
  required int total,
  required int correctFirstCount,
  required int coins,
  required int seconds,
  DateTime? now,
  String? eventId,
}) {
  return {
    ..._baseEvent('round_end', profile, now: now, eventId: eventId),
    'lesson_id': lessonId,
    'island_id': islandId,
    'round_kind': roundKind,
    'total': total,
    'correct_first_count': correctFirstCount,
    'coins': coins,
    'seconds': seconds,
  };
}

Map<String, dynamic> buildCeilingChangeEvent({
  required EventProfile profile,
  required String skill,
  required int oldCeiling,
  required int newCeiling,
  required String reason,
  DateTime? now,
  String? eventId,
}) {
  return {
    ..._baseEvent('ceiling_change', profile, now: now, eventId: eventId),
    'skill': skill,
    'old_ceiling': oldCeiling,
    'new_ceiling': newCeiling,
    'reason': reason,
  };
}

Map<String, dynamic> buildAppOpenEvent({
  required EventProfile profile,
  DateTime? now,
  String? eventId,
}) =>
    _baseEvent('app_open', profile, now: now, eventId: eventId);

Map<String, dynamic> buildProfileSelectEvent({
  required EventProfile profile,
  DateTime? now,
  String? eventId,
}) =>
    _baseEvent('profile_select', profile, now: now, eventId: eventId);

/// Kết quả ghi cho 1 câu trong lượt, phục vụ sự kiện answer.
class AnswerRecord {
  const AnswerRecord({
    required this.correctFirst,
    required this.attempts,
    required this.hintUsed,
    required this.seconds,
  });

  final bool correctFirst;
  final int attempts;

  /// Gợi ý đã hiện cho bé: ở màn cho thử lại, sai lần đầu là gợi ý
  /// tự hiện trong bong bóng linh vật. Màn không thử lại thì false.
  final bool hintUsed;

  /// Giây từ lúc câu hiện lên tới lần trả lời cuối của câu đó.
  final int seconds;
}

/// Theo dõi từng câu trong một lượt chơi: lần đầu đúng/sai, số lần
/// bấm trả lời, gợi ý đã hiện chưa, thời gian làm câu.
/// [allowRetry] = màn Luyện tập (sai lần đầu hiện gợi ý + thử lại).
class RoundTracker {
  RoundTracker({required this.allowRetry, DateTime Function()? clock})
      : _clock = clock ?? DateTime.now,
        _roundStart = (clock ?? DateTime.now)();

  final bool allowRetry;
  final DateTime Function() _clock;
  final DateTime _roundStart;

  final Map<int, DateTime> _shownAt = {};
  final Map<int, DateTime> _lastAnsweredAt = {};
  final Map<int, bool> _firstCorrect = {};
  final Map<int, int> _attempts = {};

  /// Câu thứ [index] vừa hiện lên màn hình.
  void questionShown(int index) {
    _shownAt.putIfAbsent(index, _clock);
  }

  /// Bé vừa bấm trả lời câu thứ [index] (kể cả lần thử lại).
  void answered(int index, bool correct) {
    _shownAt.putIfAbsent(index, _clock);
    _attempts[index] = (_attempts[index] ?? 0) + 1;
    _firstCorrect.putIfAbsent(index, () => correct);
    _lastAnsweredAt[index] = _clock();
  }

  bool has(int index) => _firstCorrect.containsKey(index);

  AnswerRecord? record(int index) {
    final first = _firstCorrect[index];
    if (first == null) return null;
    final shown = _shownAt[index];
    final last = _lastAnsweredAt[index];
    final seconds = (shown != null && last != null)
        ? last.difference(shown).inSeconds
        : 0;
    return AnswerRecord(
      correctFirst: first,
      attempts: _attempts[index] ?? 1,
      hintUsed: allowRetry && !first,
      seconds: seconds < 0 ? 0 : seconds,
    );
  }

  /// Tổng thời gian lượt tính tới hiện tại (giây).
  int get elapsedSeconds {
    final s = _clock().difference(_roundStart).inSeconds;
    return s < 0 ? 0 : s;
  }
}
