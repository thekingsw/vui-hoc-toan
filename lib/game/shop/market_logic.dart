// Logic thuần cho «Chợ đảo tính tiền» (F7 mục 7C.1): mỗi tuần 3 món
// chưa sở hữu được giảm giá theo phần trăm; bé tự nhập giá sau giảm.
// Không chạm DB/UI — test được độc lập.

import '../../services/quest_logic.dart' show dateHash;

/// Một món trong danh mục chợ đảo (trang phục/thuyền/cờ gộp chung).
class MarketEntry {
  const MarketEntry({
    required this.id,
    required this.name,
    required this.price,
  });

  /// Id lưu trong owned_items (trang phục dùng ownedId 'outfit_<id>').
  final String id;
  final String name;

  /// Giá gốc hiện tại (trang phục đã trừ phần món lẻ đã sở hữu).
  final int price;
}

/// Một món được giảm giá trong tuần.
class MarketDeal {
  const MarketDeal({
    required this.entry,
    required this.percent,
    required this.salePrice,
  });

  final MarketEntry entry;

  /// Phần trăm giảm (10/20/25/30/50).
  final int percent;

  /// Giá sau giảm (số nguyên xu).
  final int salePrice;

  /// Số xu được giảm.
  int get savedCoins => entry.price - salePrice;
}

/// Khóa tuần ISO của [date]: 'YYYY-Www' (tuần bắt đầu thứ Hai).
/// Cùng tuần luôn cho cùng khóa — dùng để chọn món giảm giá ổn định.
String weekKey(DateTime date) {
  // Thứ Năm của tuần ISO quyết định năm của tuần.
  final thursday = date.add(Duration(days: 4 - date.weekday));
  final jan1 = DateTime(thursday.year, 1, 1);
  // Thứ Năm đầu tiên của năm.
  final firstThursday = jan1.add(Duration(days: (4 - jan1.weekday) % 7));
  final week = 1 + thursday.difference(firstThursday).inDays ~/ 7;
  return '${thursday.year}-W${week.toString().padLeft(2, '0')}';
}

/// Phần trăm giảm cho món thứ [index] trong tuần [week] (xác định).
int percentForDeal(String week, int index) {
  const percents = [10, 20, 25, 30, 50];
  return percents[dateHash('$week#$index') % percents.length];
}

/// Giá sau khi giảm [percent]% của [price] (làm tròn xuống, tối thiểu 1).
int discountedPrice(int price, int percent) {
  final sale = price - (price * percent) ~/ 100;
  return sale < 1 ? 1 : sale;
}

/// Chọn tối đa 3 món giảm giá cho tuần [week] từ [catalog] (chỉ món
/// chưa sở hữu, giá > 0). Cùng tuần + cùng danh mục → cùng kết quả.
List<MarketDeal> pickWeeklyDeals(
  List<MarketEntry> catalog,
  Set<String> ownedIds,
  String week,
) {
  final candidates = catalog
      .where((e) => e.price > 0 && !ownedIds.contains(e.id))
      .toList()
    ..sort((a, b) => a.id.compareTo(b.id));
  if (candidates.isEmpty) return const [];
  final start = dateHash(week) % candidates.length;
  final deals = <MarketDeal>[];
  final count = candidates.length < 3 ? candidates.length : 3;
  for (var i = 0; i < count; i++) {
    final entry = candidates[(start + i) % candidates.length];
    final percent = percentForDeal(week, i);
    deals.add(MarketDeal(
      entry: entry,
      percent: percent,
      salePrice: discountedPrice(entry.price, percent),
    ));
  }
  return deals;
}

/// Kiểm tra giá bé nhập có đúng giá sau giảm không.
/// Chấp nhận khoảng trắng/dấu chấm nghìn («1.200»); chữ/ký tự khác
/// coi như chưa đúng (không phạt, cho thử lại).
bool checkDiscountAnswer(String input, int expected) {
  final cleaned = input.trim().replaceAll('.', '').replaceAll(' ', '');
  if (cleaned.isEmpty) return false;
  final value = int.tryParse(cleaned);
  return value != null && value == expected;
}

/// Gợi ý từng bước khi bé nhập chưa đúng (giọng nhẹ nhàng, không lộ
/// đáp án cuối ở bước đầu). Trả về 2 dòng gợi ý.
List<String> discountHintSteps(int price, int percent) {
  final saved = (price * percent) ~/ 100;
  return [
    '$percent% của $price là $saved.',
    'Vậy $price − $saved = ?',
  ];
}
