// Logic thuần cho huy hiệu (SPEC F4): bậc kỹ năng trên cửa sổ
// 20 câu gần nhất + phát hiện «vượt qua chính mình».

/// Bậc huy hiệu kỹ năng: 0 = chưa đạt, 1 = Đồng, 2 = Bạc, 3 = Vàng.
/// [window] = đúng/sai của tối đa 20 câu gần nhất (cũ → mới).
/// [distinctDays] = số ngày khác nhau mà các câu trong cửa sổ trải trên.
int evaluateSkillTier(List<bool> window, int distinctDays) {
  final n = window.length;
  if (n == 0) return 0;
  final correct = window.where((ok) => ok).length;
  final rate = correct / n;
  if (n >= 20 && rate >= 0.9 && distinctDays >= 2) return 3;
  if (n >= 20 && rate >= 0.8) return 2;
  if (n >= 10 && rate >= 0.7) return 1;
  return 0;
}

/// Id các huy hiệu chưa xem (seen = 0) từ hàng bảng `badges`.
/// Màn Bộ sưu tập dùng để gắn dấu «Mới» trước khi đánh dấu đã xem.
Set<String> unseenBadgeIds(List<Map<String, Object?>> rows) {
  return {
    for (final r in rows)
      if (((r['seen'] as int?) ?? 0) == 0) r['badge_id'] as String,
  };
}

/// Một lần trả lời trong nhật ký (cho detectComeback).
class AnswerEvent {
  const AnswerEvent(this.questionId, this.correct, this.day);

  final String questionId;
  final bool correct;

  /// YYYY-MM-DD giờ địa phương.
  final String day;
}

/// Đếm số lần «vượt qua chính mình»: câu từng sai ở ngày trước,
/// sau đó trả lời đúng. Mỗi câu đếm tối đa 1 lần mỗi ngày.
/// [history] theo thứ tự thời gian tăng dần.
int detectComeback(List<AnswerEvent> history) {
  final wrongBefore = <String>{};
  final wrongToday = <String>{};
  final counted = <String>{};
  var total = 0;
  String? currentDay;
  for (final e in history) {
    if (e.day != currentDay) {
      // Sang ngày mới: câu sai của các ngày trước mới đủ điều kiện.
      wrongBefore.addAll(wrongToday);
      wrongToday.clear();
      currentDay = e.day;
    }
    if (!e.correct) {
      wrongToday.add(e.questionId);
    } else if (wrongBefore.contains(e.questionId)) {
      final key = '${e.questionId}|${e.day}';
      if (counted.add(key)) total++;
    }
  }
  return total;
}

/// Mốc huy hiệu hành trình đã chạm: trả về danh sách mốc ≤ [count].
List<int> reachedMilestones(int count, List<int> milestones) =>
    milestones.where((m) => count >= m).toList();
