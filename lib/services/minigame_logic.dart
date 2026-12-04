import 'dart:math';

import 'variant_generator.dart';

/// Logic thuần cho F6 mini game («Sân chơi»): sinh bộ số cho Câu cá số,
/// thứ tự đúng, khóa thưởng xu, lời linh vật. Không đụng Flutter/DB
/// để unit test được.

/// Xu thưởng mỗi lượt mini game hoàn thành (đợt cân bằng kinh tế
/// 2026-12-04: giảm từ 5 xuống 2 để mini game không thành đường
/// cày xu thay cho học).
const int miniCoinReward = 2;

/// Tối đa số lượt có xu mỗi ngày (giảm từ 3 xuống 2 cùng đợt trên).
const int miniMaxRewardPerDay = 2;

/// Khóa nhận xu mini game: `mini:$date:$n` (n = lượt có xu thứ n trong ngày).
String miniRewardKey(String date, int n) => 'mini:$date:$n';

/// Tiền tố khóa để đếm số lượt đã nhận xu mini game hôm nay.
String miniDayPrefix(String date) => 'mini:$date:';

/// Còn được nhận xu mini game hôm nay không (trần 2 lượt/ngày).
bool canClaimMiniCoin(int claimedToday) => claimedToday < miniMaxRewardPerDay;

/// Lượt mini game có đạt điều kiện nhận xu không: phải đúng ≥ 60%
/// (câu cá: vòng đúng/tổng vòng; đại bác: câu đúng/tổng câu).
/// Chơi hết lượt mà đúng ít thì không có xu — chống cày xu không học.
bool miniCoinEligible(int correct, int total) {
  if (total <= 0) return false;
  return correct * 10 >= total * 6;
}

/// Lời linh vật ở màn kết quả mini game theo tỉ lệ đúng (DESIGN F6.5).
String miniPraiseFor(double ratio) {
  if (ratio >= 0.8) return 'Siêu quá!';
  if (ratio >= 0.5) return 'Khá lắm, con tiến bộ rồi!';
  return 'Không sao, lần sau mình thử tiếp nhé!';
}

/// Số chữ số thập phân của một số dạng hiển thị VN («3,45» -> 2, «3» -> 0).
int decimalPlacesOf(String s) {
  final t = s.trim().replaceAll('.', ',');
  final i = t.indexOf(',');
  if (i < 0) return 0;
  return t.length - i - 1;
}

/// Phần nguyên của một số dạng hiển thị VN («3,45» -> 3).
int intPartOf(String s) {
  final t = s.trim().replaceAll('.', ',');
  final i = t.indexOf(',');
  final head = i < 0 ? t : t.substring(0, i);
  return int.tryParse(head) ?? 0;
}

/// So sánh hai số thập phân dạng hiển thị bằng CalcValue (phân số chính
/// xác, không dùng double). Trả <0, 0, >0 như compareTo.
int compareDecimals(String a, String b) {
  final va = CalcValue.fromDecimal(a);
  final vb = CalcValue.fromDecimal(b);
  final left = va.num * vb.den;
  final right = vb.num * va.den;
  return left.compareTo(right);
}

/// Thứ tự đúng của [values]: danh sách chỉ số sắp theo giá trị tăng dần
/// (hoặc giảm dần khi [ascending] = false). Các giá trị phải khác nhau
/// nên thứ tự là duy nhất.
List<int> sortedOrder(List<String> values, {required bool ascending}) {
  final idx = List<int>.generate(values.length, (i) => i);
  idx.sort((i, j) {
    final c = compareDecimals(values[i], values[j]);
    return ascending ? c : -c;
  });
  return idx;
}

/// Bé chạm [chosen] trong khi con đúng kế tiếp là [expectedNext], hai số
/// cùng phần nguyên nhưng khác độ dài phần thập phân — kiểu nhầm kinh
/// điển «nhiều chữ số hơn tưởng lớn hơn» (DESIGN F6.6) thì hiện gợi ý.
bool isLengthConfusion(String chosen, String expectedNext) {
  return intPartOf(chosen) == intPartOf(expectedNext) &&
      decimalPlacesOf(chosen) != decimalPlacesOf(expectedNext);
}

/// Sinh một bộ số cho 1 vòng Câu cá số (SPEC F6):
/// - [count] số (mặc định ngẫu nhiên 4–6), giá trị khác nhau;
/// - ít nhất hai số cùng phần nguyên;
/// - ít nhất một cặp khác độ dài phần thập phân;
/// - độ khó 1: phần thập phân tối đa 1 chữ số (gồm cả số nguyên —
///   cặp khác độ dài là số nguyên vs số có 1 chữ số thập phân);
/// - độ khó 2: phần thập phân tới 3 chữ số.
/// Trả về dạng hiển thị VN (dấu phẩy), đã xáo trộn thứ tự hiển thị.
List<String> makeNumberSet(int difficulty, Random rng, {int? count}) {
  final n = count ?? (4 + rng.nextInt(3)); // 4..6
  for (var attempt = 0; attempt < 200; attempt++) {
    final set = _tryMakeSet(difficulty, rng, n);
    if (set != null) {
      set.shuffle(rng);
      return set;
    }
  }
  // Dự phòng cố định (hầu như không bao giờ tới đây).
  final fallback = difficulty <= 1
      ? <String>['3', '3,5', '4,2', '5,8', '6,1', '7,4']
      : <String>['3,45', '3,5', '3,405', '4,25', '5,8', '6,125'];
  return fallback.take(n).toList()..shuffle(rng);
}

/// Câu cá số có dùng số thập phân không theo lớp của hồ sơ:
/// lớp 3 học số tự nhiên nên chơi bộ số tự nhiên; các lớp khác
/// (mặc định lớp 5) chơi số thập phân như cũ.
bool fishingUsesDecimals(int grade) => grade != 3;

/// Bộ số cho 1 vòng Câu cá số theo lớp của hồ sơ + số vòng (0-based):
/// - lớp 3: số tự nhiên, độ khó tăng theo vòng (vòng 0–1 dễ,
///   vòng 2–3 trung bình, vòng 4 khó);
/// - lớp khác: số thập phân như cũ (vòng 0–1 độ khó 1, còn lại 2).
List<String> makeFishingNumberSet({
  required int grade,
  required int round,
  required Random rng,
  required int count,
}) {
  if (!fishingUsesDecimals(grade)) {
    final difficulty = round < 2 ? 1 : (round < 4 ? 2 : 3);
    return makeNaturalNumberSet(difficulty, rng, count: count);
  }
  final difficulty = round < 2 ? 1 : 2;
  return makeNumberSet(difficulty, rng, count: count);
}

/// Sinh một bộ số TỰ NHIÊN cho 1 vòng Câu cá số (hồ sơ lớp 3):
/// - [count] số (mặc định ngẫu nhiên 4–6), giá trị khác nhau;
/// - phạm vi theo độ khó: 1 → tới 1 000, 2 → tới 10 000, 3 → tới 100 000;
/// - ít nhất một cặp gần nhau: cùng số chữ số, chỉ khác nhau ở
///   hàng thấp (hàng đơn vị/chục/trăm...) để bé phải so sánh kỹ.
/// Trả về dạng hiển thị (số nguyên thuần), đã xáo trộn thứ tự hiển thị.
List<String> makeNaturalNumberSet(int difficulty, Random rng, {int? count}) {
  final n = count ?? (4 + rng.nextInt(3)); // 4..6
  for (var attempt = 0; attempt < 200; attempt++) {
    final set = _tryMakeNaturalSet(difficulty, rng, n);
    if (set != null) {
      set.shuffle(rng);
      return set;
    }
  }
  // Dự phòng cố định (hầu như không bao giờ tới đây).
  final fallback = difficulty <= 1
      ? <String>['128', '182', '245', '367', '489', '512']
      : difficulty == 2
          ? <String>['1245', '1254', '2380', '3672', '4890', '5123']
          : <String>['12450', '12405', '23800', '36720', '48900', '51230'];
  return fallback.take(n).toList()..shuffle(rng);
}

int _pow10(int e) {
  var r = 1;
  for (var i = 0; i < e; i++) {
    r *= 10;
  }
  return r;
}

List<String>? _tryMakeNaturalSet(int difficulty, Random rng, int n) {
  // Phạm vi + số chữ số của cặp gần nhau theo độ khó.
  final (minValue, maxValue, pairDigits) = switch (difficulty) {
    <= 1 => (10, 1000, 3),
    2 => (100, 10000, 4),
    _ => (1000, 100000, 5),
  };
  final values = <int>{};

  // Cặp gần nhau: cùng số chữ số, khác nhau ở một hàng thấp.
  final pairLo = _pow10(pairDigits - 1);
  final pairHi = _pow10(pairDigits) - 1;
  final a = pairLo + rng.nextInt(pairHi - pairLo + 1);
  final place = _pow10(rng.nextInt(pairDigits - 1)); // 1, 10, 100...
  var b = a + (1 + rng.nextInt(9)) * place;
  if (b > pairHi) b = a - (1 + rng.nextInt(9)) * place;
  if (b < pairLo || b == a) return null;
  values.add(a);
  values.add(b);

  var guard = 0;
  while (values.length < n && guard++ < 200) {
    values.add(minValue + rng.nextInt(maxValue - minValue + 1));
  }
  if (values.length < n) return null;
  return values.map((v) => '$v').toList();
}

List<String>? _tryMakeSet(int difficulty, Random rng, int n) {
  final values = <String>[];
  final seen = <CalcValue>{};

  bool add(String s) {
    final v = CalcValue.fromDecimal(s);
    if (seen.contains(v)) return false;
    seen.add(v);
    values.add(s);
    return true;
  }

  String makeNumber(int intPart, int places) {
    if (places == 0) return '$intPart';
    // Chữ số thập phân đầu khác 0 để tránh số «x,0» trùng số nguyên x.
    final digits = StringBuffer('${1 + rng.nextInt(9)}');
    for (var i = 1; i < places; i++) {
      digits.write(rng.nextInt(10));
    }
    return '$intPart,$digits';
  }

  final base = 2 + rng.nextInt(8); // phần nguyên gốc 2..9
  if (difficulty <= 1) {
    // Cặp cùng phần nguyên + khác độ dài: số nguyên và số 1 chữ số.
    if (!add(makeNumber(base, 0))) return null;
    if (!add(makeNumber(base, 1))) return null;
    var guard = 0;
    while (values.length < n && guard++ < 100) {
      final ip = 1 + rng.nextInt(9);
      final places = rng.nextBool() ? 0 : 1;
      add(makeNumber(ip, places));
    }
  } else {
    // Cặp cùng phần nguyên, độ dài 1 và 2 (hoặc 3) chữ số.
    final longPlaces = 2 + rng.nextInt(2); // 2 hoặc 3
    if (!add(makeNumber(base, 1))) return null;
    if (!add(makeNumber(base, longPlaces))) return null;
    var guard = 0;
    while (values.length < n && guard++ < 100) {
      final ip = rng.nextBool() ? base : 1 + rng.nextInt(9);
      final places = 1 + rng.nextInt(3); // 1..3
      add(makeNumber(ip, places));
    }
  }
  if (values.length < n) return null;
  return values;
}
