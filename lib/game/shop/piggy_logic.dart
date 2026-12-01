// Logic thuần cho «Ước mơ + Ống heo» (F7 mục 7C.2): cất xu vào heo,
// mỗi Chủ nhật heo đẻ lãi 10% (tối đa 30 xu/tuần), rút bất cứ lúc nào.
// Không chạm DB/UI — test được độc lập.

import 'market_logic.dart' show weekKey;

/// Trần lãi ống heo mỗi tuần (xu).
const int piggyInterestCap = 30;

/// Phần trăm lãi ống heo mỗi tuần.
const int piggyInterestPercent = 10;

/// Lãi của [balance] xu trong heo: 10%, làm tròn xuống, trần 30 xu.
int piggyInterest(int balance) {
  if (balance <= 0) return 0;
  final raw = (balance * piggyInterestPercent) ~/ 100;
  return raw > piggyInterestCap ? piggyInterestCap : raw;
}

/// Chủ nhật của tuần chứa [date] (tuần bắt đầu thứ Hai).
DateTime piggySundayOf(DateTime date) =>
    DateTime(date.year, date.month, date.day)
        .add(Duration(days: 7 - date.weekday));

/// Khóa chống nhận lãi lặp cho tuần chứa [date]: `piggy:<tuần ISO>`.
String piggyWeekKey(DateTime date) => 'piggy:${weekKey(date)}';

/// Lãi heo được nhận hôm nay không: chỉ vào Chủ nhật và chưa nhận
/// lãi của tuần này. [today] là ngày hiện tại, [lastInterestWeek]
/// là tuần ISO lần nhận gần nhất (null = chưa nhận lần nào).
bool piggyInterestDue(DateTime today, String? lastInterestWeek) {
  if (today.weekday != DateTime.sunday) return false;
  return lastInterestWeek != weekKey(today);
}

/// Số xu còn thiếu để đạt ước mơ (không âm).
int wishRemaining(int price, int coins) =>
    price > coins ? price - coins : 0;

/// Tỉ lệ tiến độ tới ước mơ 0..1 (giá 0 → coi như đã đủ).
double wishFraction(int price, int coins) {
  if (price <= 0) return 1;
  final f = coins / price;
  return f > 1 ? 1 : f;
}

/// Đã đủ xu mua món ước mơ chưa.
bool wishReached(int price, int coins) => price > 0 && coins >= price;
