// Test logic thuần Ước mơ + Ống heo (F7 mục 7C.2).
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/shop/market_logic.dart' show weekKey;
import 'package:toan_lop_5/game/shop/piggy_logic.dart';

void main() {
  test('piggyInterest: 10% làm tròn xuống, trần 30 xu', () {
    expect(piggyInterest(0), 0);
    expect(piggyInterest(-50), 0);
    expect(piggyInterest(200), 20); // ví dụ trong F7
    expect(piggyInterest(105), 10);
    expect(piggyInterest(299), 29);
    expect(piggyInterest(300), 30);
    expect(piggyInterest(1000), 30); // chạm trần
  });

  test('piggySundayOf: luôn ra Chủ nhật của tuần', () {
    // 30/11/2026 thứ Hai → Chủ nhật 6/12/2026.
    expect(piggySundayOf(DateTime(2026, 11, 30)), DateTime(2026, 12, 6));
    // Chủ nhật tự nó.
    expect(piggySundayOf(DateTime(2026, 12, 6)), DateTime(2026, 12, 6));
    expect(piggySundayOf(DateTime(2026, 12, 6)).weekday, DateTime.sunday);
  });

  test('piggyWeekKey: khóa chống nhận lặp piggy:<tuần>', () {
    final sunday = DateTime(2026, 12, 6);
    expect(piggyWeekKey(sunday), 'piggy:${weekKey(sunday)}');
    // Hai Chủ nhật liên tiếp khác khóa.
    expect(piggyWeekKey(sunday),
        isNot(piggyWeekKey(sunday.add(const Duration(days: 7)))));
  });

  test('piggyInterestDue: chỉ Chủ nhật và chưa nhận tuần này', () {
    final sunday = DateTime(2026, 12, 6);
    final monday = DateTime(2026, 11, 30);
    expect(piggyInterestDue(sunday, null), isTrue);
    expect(piggyInterestDue(sunday, weekKey(sunday)), isFalse);
    expect(piggyInterestDue(sunday, '2026-W48'), isTrue);
    expect(piggyInterestDue(monday, null), isFalse);
  });

  test('wishRemaining/wishFraction/wishReached', () {
    expect(wishRemaining(450, 365), 85); // ví dụ F7 «Còn 85 xu»
    expect(wishRemaining(100, 150), 0);
    expect(wishFraction(200, 50), 0.25);
    expect(wishFraction(200, 500), 1);
    expect(wishFraction(0, 0), 1);
    expect(wishReached(200, 200), isTrue);
    expect(wishReached(200, 199), isFalse);
    expect(wishReached(0, 100), isFalse);
  });
}
