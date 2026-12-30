import 'dart:convert';

import 'package:http/http.dart' as http;

import '../game/treasure_logic.dart';
import 'data_update_service.dart' show contentBaseUrl;

/// Lịch đợt thi Đảo Kho Báu anh đặt trên Soạn bài, app tải qua
/// /sync/treasure.json (cùng cơ chế season/messages). Chưa đặt
/// lịch / không có mạng: mặc định cuối tháng, chế độ TEST câu
/// giả (đề thật soạn sau), không tính thành tích thật.
class TreasureSchedule {
  const TreasureSchedule({
    required this.eventDate,
    required this.kind,
    required this.testMode,
    required this.title,
    this.eventId = '',
    this.monthIndex = 1,
    this.scopeToLessonByGrade = const {},
  });

  final DateTime eventDate;
  final TreasureKind kind;

  /// true = thi bằng 15 câu giả, thưởng/thành tích chỉ giả lập.
  final bool testMode;
  final String title;

  /// Mã đợt thi, khóa chống thi/thưởng lặp theo hồ sơ.
  final String eventId;

  /// Tháng thứ mấy của kỳ (1..5) để phân bổ lũy kế 6-4.
  /// Tháng 1: 12 câu mới + 3 câu nền học kỳ 1 (anh chốt
  /// 30/12/2026).
  final int monthIndex;

  /// Mốc phạm vi anh chốt tay khi mở đảo: lớp → bài cuối cùng
  /// được nhặt câu (lesson_id). Lớp không có mốc = chưa mở thi
  /// thật cho lớp đó.
  final Map<int, String> scopeToLessonByGrade;

  factory TreasureSchedule.fallback([DateTime? now]) {
    final n = now ?? DateTime.now();
    return TreasureSchedule(
      eventDate: treasureDefaultDate(n.year, n.month),
      kind: TreasureKind.month,
      testMode: true,
      title: 'Thi tháng Đảo Kho Báu',
    );
  }

  static TreasureSchedule? fromJson(Map<String, dynamic> json) {
    final raw = json['event_date'] as String? ?? '';
    final date = DateTime.tryParse(raw);
    if (date == null) return null;
    final scope = <int, String>{};
    final rawScope = json['scope_to_lesson_by_grade'];
    if (rawScope is Map) {
      for (final e in rawScope.entries) {
        final grade = int.tryParse('${e.key}');
        final lesson = '${e.value}'.trim();
        if (grade != null && lesson.isNotEmpty) scope[grade] = lesson;
      }
    }
    return TreasureSchedule(
      eventDate: DateTime(date.year, date.month, date.day),
      kind: json['kind'] == 'term' ? TreasureKind.term : TreasureKind.month,
      testMode: json['test_mode'] != false,
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? json['title'] as String
          : 'Đảo Kho Báu',
      eventId: (json['event_id'] as String?)?.trim() ?? '',
      monthIndex: (json['month_index'] as num?)?.toInt() ?? 1,
      scopeToLessonByGrade: scope,
    );
  }

  int daysUntil(DateTime today) => DateTime(
        eventDate.year,
        eventDate.month,
        eventDate.day,
      ).difference(DateTime(today.year, today.month, today.day)).inDays;
}

Future<TreasureSchedule> fetchTreasureSchedule() async {
  try {
    final res = await http
        .get(Uri.parse(
            '${contentBaseUrl}treasure.json?t=${DateTime.now().millisecondsSinceEpoch}'))
        .timeout(const Duration(seconds: 3));
    if (res.statusCode == 200) {
      final parsed = TreasureSchedule.fromJson(
          jsonDecode(utf8.decode(res.bodyBytes)) as Map<String, dynamic>);
      if (parsed != null) return parsed;
    }
  } catch (_) {
    // Không có mạng/lịch: dùng mặc định cuối tháng + TEST.
  }
  return TreasureSchedule.fallback();
}
