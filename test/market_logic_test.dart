// Test logic thuần Chợ đảo tính tiền (F7 mục 7C.1).
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/shop/market_logic.dart';

void main() {
  const catalog = <MarketEntry>[
    MarketEntry(id: 'outfit_voyage', name: 'Du lịch biển', price: 120),
    MarketEntry(id: 'outfit_diver', name: 'Thợ lặn', price: 150),
    MarketEntry(id: 'outfit_cool', name: 'Ngầu lòi', price: 200),
    MarketEntry(id: 'outfit_captain', name: 'Thuyền trưởng', price: 220),
    MarketEntry(id: 'outfit_explorer', name: 'Nhà thám hiểm', price: 320),
    MarketEntry(id: 'outfit_pirate', name: 'Hải tặc vẹt', price: 450),
    MarketEntry(id: 'boat_star', name: 'Thuyền buồm sao', price: 250),
    MarketEntry(id: 'boat_gold', name: 'Thuyền vàng', price: 300),
    MarketEntry(id: 'flag_special', name: 'Cờ đảo đặc biệt', price: 80),
    MarketEntry(id: 'boat_wood', name: 'Thuyền gỗ', price: 0),
  ];

  test('weekKey: cùng tuần cùng khóa, sang tuần khác khóa', () {
    // 30/11/2026 là thứ Hai; 6/12/2026 là Chủ nhật cùng tuần ISO.
    expect(weekKey(DateTime(2026, 11, 30)), weekKey(DateTime(2026, 12, 6)));
    expect(weekKey(DateTime(2026, 11, 30)),
        isNot(weekKey(DateTime(2026, 12, 7))));
    // Đầu năm: 1/1/2027 (thứ Sáu) thuộc tuần ISO của năm 2026.
    expect(weekKey(DateTime(2027, 1, 1)), '2026-W53');
    // 4/1/2027 (thứ Hai) là tuần 1 của 2027.
    expect(weekKey(DateTime(2027, 1, 4)), '2027-W01');
  });

  test('discountedPrice: đúng phép tính phần trăm lớp 5', () {
    expect(discountedPrice(150, 20), 120); // ví dụ trong F7
    expect(discountedPrice(200, 25), 150);
    expect(discountedPrice(80, 50), 40);
    expect(discountedPrice(120, 10), 108);
    expect(discountedPrice(90, 30), 63);
    expect(discountedPrice(100, 100), 1); // tối thiểu 1 xu
  });

  test('pickWeeklyDeals: 3 món, ổn định theo tuần, bỏ món đã có + giá 0', () {
    final week = weekKey(DateTime(2026, 11, 30));
    final a = pickWeeklyDeals(catalog, const {}, week);
    final b = pickWeeklyDeals(catalog, const {}, week);
    expect(a.length, 3);
    expect(a.map((d) => d.entry.id), b.map((d) => d.entry.id));
    expect(a.map((d) => d.percent), b.map((d) => d.percent));
    // Không bao giờ chọn thuyền gỗ giá 0.
    expect(a.any((d) => d.entry.id == 'boat_wood'), isFalse);
    // Món đã sở hữu bị loại.
    final owned = {a.first.entry.id};
    final c = pickWeeklyDeals(catalog, owned, week);
    expect(c.any((d) => d.entry.id == a.first.entry.id), isFalse);
    // Giá sau giảm khớp hàm thuần.
    for (final d in a) {
      expect(d.salePrice, discountedPrice(d.entry.price, d.percent));
      expect(d.savedCoins, d.entry.price - d.salePrice);
    }
  });

  test('pickWeeklyDeals: danh mục ít món thì lấy hết, trống thì rỗng', () {
    final week = weekKey(DateTime(2026, 11, 30));
    final two = pickWeeklyDeals(catalog.sublist(0, 2), const {}, week);
    expect(two.length, 2);
    expect(pickWeeklyDeals(const [], const {}, week), isEmpty);
    expect(
      pickWeeklyDeals(catalog, catalog.map((e) => e.id).toSet(), week),
      isEmpty,
    );
  });

  test('checkDiscountAnswer: đúng/sai, chấp nhận dấu chấm nghìn', () {
    expect(checkDiscountAnswer('120', 120), isTrue);
    expect(checkDiscountAnswer(' 120 ', 120), isTrue);
    expect(checkDiscountAnswer('1.200', 1200), isTrue);
    expect(checkDiscountAnswer('121', 120), isFalse);
    expect(checkDiscountAnswer('', 120), isFalse);
    expect(checkDiscountAnswer('abc', 120), isFalse);
    expect(checkDiscountAnswer('12,5', 125), isFalse);
  });

  test('discountHintSteps: gợi ý từng bước như F7', () {
    final steps = discountHintSteps(150, 20);
    expect(steps[0], '20% của 150 là 30.');
    expect(steps[1], 'Vậy 150 − 30 = ?');
  });

  test('percentForDeal: luôn thuộc tập 10/20/25/30/50', () {
    for (var w = 0; w < 60; w++) {
      final week = weekKey(DateTime(2026, 1, 5).add(Duration(days: w * 7)));
      for (var i = 0; i < 3; i++) {
        expect([10, 20, 25, 30, 50], contains(percentForDeal(week, i)));
      }
    }
  });
}
