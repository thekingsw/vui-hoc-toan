import 'dart:math';

import '../models/question.dart';

/// Logic thuần cho «game feel» trong một lượt trả lời (đợt A+B
/// 2026-12-04): mốc combo leo thang, rương bất ngờ, thanh tiến
/// trình endowed, nhịp sắp xếp câu Luyện tập.
/// Không đụng Flutter/DB để unit test được.

/// Các mốc combo có hiệu ứng leo thang: 3 = sao lấp lánh,
/// 5 = rương bất ngờ, 8 = linh vật ăn mừng lớn.
const List<int> comboMilestones = [3, 5, 8];

/// Combo vừa chạm mốc leo thang nào (trả về đúng mốc, null nếu
/// không phải mốc). Chỉ kích hoạt đúng tại mốc, không lặp lại
/// ở các combo cao hơn.
int? comboMilestoneReached(int combo) =>
    comboMilestones.contains(combo) ? combo : null;

/// Xu trong rương bất ngờ ở combo 5: ngẫu nhiên 3–5 xu.
int comboChestCoins(Random rng) => 3 + rng.nextInt(3);

/// Khóa nhận xu rương bất ngờ: duy nhất theo lượt chơi.
String comboChestKey(String sessionId) => 'combochest:$sessionId';

/// Trần rương bất ngờ có xu mỗi ngày cho mỗi hồ sơ (chống cày xu
/// bằng cách thoát–vào lại lượt chơi). Chạm trần thì rương vẫn mở
/// ra lời khen nhưng 0 xu.
const int maxComboChestsPerDay = 3;

/// Khóa nhận xu rương bất ngờ theo ngày:
/// `combochest:<yyyy-MM-dd>:<sessionId>` — duy nhất theo lượt chơi
/// và đếm được số rương đã nhận trong ngày theo tiền tố.
String comboChestKeyForDay(String sessionId, String date) =>
    'combochest:$date:$sessionId';

/// Tiền tố đếm số rương bất ngờ đã nhận trong [date].
String comboChestDayPrefix(String date) => 'combochest:$date:';

/// Còn được nhận xu rương bất ngờ hôm nay không
/// (chưa quá [maxComboChestsPerDay] rương).
bool canClaimComboChest(int claimedToday) =>
    claimedToday < maxComboChestsPerDay;

/// Tỉ lệ đầy của thanh tiến trình lượt (endowed progress):
/// bắt đầu đã đầy sẵn [start] (mặc định 15%) để bé thấy «đã đi
/// được một phần», tăng dần tới 100% khi xong câu cuối.
/// [done] = số câu đã trả lời xong, [total] = tổng số câu.
double sessionProgress(int done, int total, {double start = 0.15}) {
  if (total <= 0) return 1;
  final d = done.clamp(0, total);
  return start + (1 - start) * (d / total);
}

/// Đang ở 2 câu cuối của lượt (hiện chữ cổ vũ «Sắp thắng rồi!»).
/// [done] = số câu đã trả lời xong.
bool isNearFinish(int done, int total) {
  if (total <= 0) return false;
  return total - done <= 2;
}

/// Sắp xếp lại thứ tự hiển thị cho 1 lượt Luyện tập theo nhịp:
/// - 2 câu đầu: 2 câu dễ nhất (difficulty thấp nhất; cùng độ khó
///   thì ưu tiên câu đã từng đúng, rồi câu chưa làm, rồi câu
///   từng sai) để khởi động nhẹ nhàng;
/// - các câu giữa: khó dần (difficulty tăng dần);
/// - câu cuối: câu vừa sức (difficulty gần trung vị nhất) để
///   kết thúc lượt bằng một câu làm được.
/// Không đổi tập câu đã chọn, chỉ đổi thứ tự. Lượt ≤ 3 câu giữ
/// nguyên thứ tự.
List<Question> arrangePracticeOrder(
  List<Question> picked, {
  Set<String> answeredIds = const {},
  Set<String> wrongIds = const {},
}) {
  if (picked.length <= 3) return List.of(picked);

  // Thứ hạng «dễ trước»: difficulty tăng dần; cùng difficulty:
  // đã từng đúng (0) < chưa làm (1) < từng sai (2).
  int easeRank(Question q) {
    if (wrongIds.contains(q.id)) return 2;
    if (answeredIds.contains(q.id)) return 0;
    return 1;
  }

  final byEase = List<Question>.of(picked)
    ..sort((a, b) {
      final d = a.difficulty.compareTo(b.difficulty);
      if (d != 0) return d;
      return easeRank(a).compareTo(easeRank(b));
    });

  final first = byEase.take(2).toList();
  final rest = byEase.skip(2).toList();

  // Câu cuối vừa sức: difficulty gần trung vị của cả lượt nhất;
  // hòa thì lấy câu dễ hơn (đứng trước trong thứ tự dễ).
  final diffs = picked.map((q) => q.difficulty).toList()..sort();
  final median = diffs[diffs.length ~/ 2];
  var lastIndex = 0;
  var bestGap = (rest[0].difficulty - median).abs();
  for (var i = 1; i < rest.length; i++) {
    final gap = (rest[i].difficulty - median).abs();
    if (gap < bestGap) {
      bestGap = gap;
      lastIndex = i;
    }
  }
  final last = rest.removeAt(lastIndex);

  // Phần giữa khó dần (rest đã theo thứ tự dễ → khó sẵn).
  return [...first, ...rest, last];
}
