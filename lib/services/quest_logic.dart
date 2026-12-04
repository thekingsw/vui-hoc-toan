// Logic thuần cho Nhiệm vụ ngày + chuỗi ngày (SPEC F2).
// Không chạm DB/UI — test được độc lập.

/// Định nghĩa 1 nhiệm vụ ngày lúc chốt (chưa có tiến độ).
class QuestDef {
  const QuestDef(this.id, this.target, [this.extra]);

  final String id;
  final int target;

  /// Tên kỹ năng cho `weak_skill`.
  final String? extra;

  @override
  String toString() => 'QuestDef($id, $target, $extra)';
}

/// Ngày theo giờ địa phương, định dạng YYYY-MM-DD.
String todayString(DateTime now) {
  final y = now.year.toString().padLeft(4, '0');
  final m = now.month.toString().padLeft(2, '0');
  final d = now.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

/// Khoảng cách ngày giữa 2 chuỗi YYYY-MM-DD (b − a), tính bằng UTC
/// để khỏi lệch giờ.
int dayGap(String a, String b) {
  DateTime parse(String s) {
    final p = s.split('-');
    return DateTime.utc(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
  }

  return parse(b).difference(parse(a)).inDays;
}

/// Hash ổn định của chuỗi ngày (không dùng String.hashCode vì không
/// đảm bảo giống nhau giữa các lần chạy).
int dateHash(String date) {
  var h = 0;
  for (final c in date.codeUnits) {
    h = (h * 31 + c) & 0x7fffffff;
  }
  return h;
}

/// Chọn 3 nhiệm vụ cho [date] (luôn khác nhau, ổn định theo ngày).
///
/// - Ô A: `review_due` nếu câu đến hạn ≥ 3 (mục tiêu min(10, đến hạn)),
///   không thì `practice_one`.
/// - Ô B: `new_lesson`/`combo3` theo chẵn lẻ hash ngày; hết bài chưa
///   xem thì `combo3`.
/// - Ô C: `weak_skill` nếu có kỹ năng yếu, không thì cái đầu tiên chưa
///   dùng trong [practice_one, combo3, new_lesson] (bỏ new_lesson khi
///   không còn bài chưa xem để nhiệm vụ luôn làm được).
List<QuestDef> pickDailyQuests({
  required String date,
  required int dueReviewCount,
  required String? weakSkill,
  required bool hasUnviewedLesson,
}) {
  final quests = <QuestDef>[];

  // Ô A.
  if (dueReviewCount >= 3) {
    quests.add(QuestDef('review_due', dueReviewCount > 10 ? 10 : dueReviewCount));
  } else {
    quests.add(const QuestDef('practice_one', 1));
  }

  // Ô B.
  final wantLesson = dateHash(date).isEven;
  if (wantLesson && hasUnviewedLesson) {
    quests.add(const QuestDef('new_lesson', 1));
  } else {
    quests.add(const QuestDef('combo3', 3));
  }

  // Ô C.
  if (weakSkill != null && weakSkill.isNotEmpty) {
    quests.add(QuestDef('weak_skill', 5, weakSkill));
  } else {
    final used = quests.map((q) => q.id).toSet();
    const fallback = ['practice_one', 'combo3', 'new_lesson'];
    for (final id in fallback) {
      if (used.contains(id)) continue;
      if (id == 'new_lesson' && !hasUnviewedLesson) continue;
      quests.add(QuestDef(id, id == 'combo3' ? 3 : 1));
      break;
    }
    // Trường hợp hiếm: đã xem hết bài, chưa có kỹ năng yếu, hộp ôn
    // trống — chỉ còn 2 nhiệm vụ khả thi. Dự phòng cuối `answer_any`
    // (làm 10 câu bất kỳ) để luôn đủ 3 nhiệm vụ khác nhau.
    if (quests.length < 3) {
      quests.add(const QuestDef('answer_any', 10));
    }
  }

  return quests;
}

/// Trạng thái chuỗi ngày (bảng streak_state).
class StreakState {
  const StreakState({
    this.current = 0,
    this.best = 0,
    this.lastActive,
    this.shields = 0,
    this.runStart,
    this.month,
    this.missedDays = 0,
  });

  final int current;
  final int best;
  final String? lastActive;

  /// Khiên giữ chuỗi (luật cũ, không còn dùng từ đợt rương mốc
  /// 2026-12-04 — giữ field/cột để tương thích dữ liệu cũ).
  final int shields;
  final String? runStart;

  /// Tháng (yyyy-MM) của chuỗi hiện tại — sang tháng mới chuỗi
  /// reset về 0 và mốc thưởng nhận lại được.
  final String? month;

  /// Số ngày nghỉ liên tiếp đã tính tới lần chốt gần nhất
  /// (kể từ [lastActive]) — để lùi mốc đúng 1 lần mỗi 3 ngày nghỉ.
  final int missedDays;

  StreakState copyWith({
    int? current,
    int? best,
    String? lastActive,
    int? shields,
    String? runStart,
    bool clearRunStart = false,
    String? month,
    int? missedDays,
  }) {
    return StreakState(
      current: current ?? this.current,
      best: best ?? this.best,
      lastActive: lastActive ?? this.lastActive,
      shields: shields ?? this.shields,
      runStart: clearRunStart ? null : (runStart ?? this.runStart),
      month: month ?? this.month,
      missedDays: missedDays ?? this.missedDays,
    );
  }
}

/// Tháng (yyyy-MM) của một chuỗi ngày YYYY-MM-DD.
String monthOf(String date) => date.substring(0, 7);

/// Các mốc thưởng của chuỗi ngày.
const List<int> streakMilestones = [3, 7, 14, 30];

/// Mốc ngay trước [current] trong thang 0/3/7/14/30
/// (vd 5 → 3, 3 → 0, 8 → 7, 30 → 14, 31 → 30).
int previousMilestone(int current) {
  var prev = 0;
  for (final m in streakMilestones) {
    if (m < current) prev = m;
  }
  return prev;
}

/// Mốc kế tiếp sau [current] (null nếu đã qua mốc 30).
int? nextMilestone(int current) {
  for (final m in streakMilestones) {
    if (m > current) return m;
  }
  return null;
}

/// Tổng số ngày của đường mốc thưởng (0 → 30 ngày).
const int streakTrackDays = 30;

/// Vị trí tỉ lệ (0..1) của mốc thứ [index] (0-based) khi [count]
/// mốc được giãn đều trên thanh: mốc i nằm giữa ô thứ i,
/// tức (i + 0.5) / count. Giãn đều theo thứ tự thay vì theo tỉ lệ
/// ngày để 2 mốc đầu (3 và 7 ngày) không sát nhau.
double milestoneSlotFraction(int index, int count) {
  if (count <= 0) return 0.0;
  return ((index + 0.5) / count).clamp(0.0, 1.0);
}

/// Vị trí tỉ lệ (0..1) của ngọn lửa tiến độ theo số ngày [current]:
/// nội suy tuyến tính giữa các mốc đã giãn đều — 0 ngày ở đầu thanh,
/// đạt đúng ngày của mốc nào thì ngọn lửa đứng đúng mốc đó, giữa
/// 2 mốc thì nội suy theo tỉ lệ ngày, từ mốc cuối (30) trở đi
/// đứng ở mốc cuối.
double streakProgressFraction(int current) {
  if (current <= 0) return 0.0;
  final count = streakMilestones.length;
  var prevDay = 0;
  var prevFraction = 0.0;
  for (var i = 0; i < count; i++) {
    final day = streakMilestones[i];
    final fraction = milestoneSlotFraction(i, count);
    if (current <= day) {
      final span = day - prevDay;
      final t = span <= 0 ? 1.0 : (current - prevDay) / span;
      return (prevFraction + (fraction - prevFraction) * t).clamp(0.0, 1.0);
    }
    prevDay = day;
    prevFraction = fraction;
  }
  return prevFraction;
}

/// Tên rương của từng mốc (hiển thị cho bé).
String streakChestName(int milestone) => switch (milestone) {
      3 => 'Rương Đồng',
      7 => 'Rương Bạc',
      14 => 'Rương Vàng',
      30 => 'Rương Kim Cương',
      _ => 'Rương',
    };

/// Ảnh rương của từng mốc (đóng / mở).
String streakChestAsset(int milestone, {bool open = false}) {
  final name = switch (milestone) {
    3 => 'bronze',
    7 => 'silver',
    14 => 'gold',
    _ => 'diamond',
  };
  return 'assets/images/streak/chest_$name${open ? '_open' : ''}.webp';
}

/// Khóa nhận xu mốc chuỗi theo tháng — tháng mới nhận lại được.
String streakRewardKey(int milestone, String month) =>
    'streak:m$milestone:$month';

/// Tháng hiệu lực của trạng thái (dữ liệu cũ chưa có cột month thì
/// suy từ ngày hoạt động cuối).
String? _effectiveMonth(StreakState state) =>
    state.month ??
    (state.lastActive != null ? monthOf(state.lastActive!) : null);

/// Chốt chuỗi khi mở app ngày [today] theo luật mới (2026-12-04):
/// - Sang tháng mới: chuỗi reset về 0 (giữ kỷ lục [best]).
/// - Nghỉ 1–2 ngày liên tiếp: chuỗi giữ nguyên.
/// - Mỗi 3 ngày nghỉ liên tiếp: chuỗi lùi về mốc trước
///   (5 → 3, nghỉ tiếp 3 ngày nữa → 0).
/// Đồng hồ chỉnh lùi (today < last_active) thì không đổi gì.
StreakState settleStreak(StreakState state, String today) {
  final todayMonth = monthOf(today);
  final effMonth = _effectiveMonth(state);
  if (effMonth != null && effMonth != todayMonth) {
    return state.copyWith(
      current: 0,
      missedDays: 0,
      month: todayMonth,
      clearRunStart: true,
    );
  }
  final last = state.lastActive;
  if (last == null) {
    return state.month == null ? state.copyWith(month: todayMonth) : state;
  }
  final gap = dayGap(last, today);
  if (gap <= 0) return state; // cùng ngày hoặc đồng hồ lùi.
  final missedTotal = gap - 1;
  if (missedTotal <= 2) {
    return state.copyWith(missedDays: missedTotal, month: todayMonth);
  }
  // Mỗi 3 ngày nghỉ liên tiếp lùi 1 mốc; trừ số lần đã lùi ở các
  // lần chốt trước (suy từ missedDays đã lưu).
  final dropsTotal = missedTotal ~/ 3;
  final dropsApplied = state.missedDays ~/ 3;
  var current = state.current;
  for (var i = dropsApplied; i < dropsTotal && current > 0; i++) {
    current = previousMilestone(current);
  }
  return state.copyWith(
    current: current,
    missedDays: missedTotal,
    month: todayMonth,
    clearRunStart: current == 0,
  );
}

/// Đánh dấu hôm nay có hoạt động (≥ 5 câu). Đã tính hôm nay rồi thì
/// không làm gì. Sang tháng mới thì bắt đầu chuỗi mới từ 1.
StreakState markActive(StreakState state, String today) {
  if (state.lastActive == today) return state;
  final todayMonth = monthOf(today);
  final effMonth = _effectiveMonth(state);
  if (effMonth != null && effMonth != todayMonth) {
    return state.copyWith(
      current: 1,
      best: state.best > 1 ? state.best : 1,
      lastActive: today,
      missedDays: 0,
      month: todayMonth,
      runStart: today,
    );
  }
  final current = state.current + 1;
  return state.copyWith(
    current: current,
    best: current > state.best ? current : state.best,
    lastActive: today,
    missedDays: 0,
    month: todayMonth,
    runStart: state.runStart ?? today,
  );
}

/// Xu thưởng mốc chuỗi (0 nếu không phải mốc).
int streakRewardFor(int current) => switch (current) {
      3 => 20,
      7 => 50,
      14 => 100,
      30 => 200,
      _ => 0,
    };

/// Theo dõi ngày hiện tại để phát hiện lúc qua ngày mới khi app
/// quay lại từ nền. Trước đây `ensureToday` chỉ chạy ở màn chờ
/// (khởi động lạnh) nên app sống qua đêm sẽ giữ nguyên nhiệm vụ
/// của hôm qua.
class DayTracker {
  String? _lastDay;

  /// True nếu [now] thuộc ngày khác lần kiểm tra trước (lần đầu
  /// luôn true). Mỗi lần gọi đều ghi lại ngày hiện tại.
  bool dayChanged(DateTime now) {
    final today = todayString(now);
    if (_lastDay == today) return false;
    _lastDay = today;
    return true;
  }
}
