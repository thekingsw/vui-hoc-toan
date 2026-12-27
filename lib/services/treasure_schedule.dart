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
  });

  final DateTime eventDate;
  final TreasureKind kind;

  /// true = thi bằng 15 câu giả, thưởng/thành tích chỉ giả lập.
  final bool testMode;
  final String title;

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
    return TreasureSchedule(
      eventDate: DateTime(date.year, date.month, date.day),
      kind: json['kind'] == 'term' ? TreasureKind.term : TreasureKind.month,
      testMode: json['test_mode'] != false,
      title: (json['title'] as String?)?.trim().isNotEmpty == true
          ? json['title'] as String
          : 'Đảo Kho Báu',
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
