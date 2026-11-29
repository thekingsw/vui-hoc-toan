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
  });

  final int current;
  final int best;
  final String? lastActive;
  final int shields;
  final String? runStart;

  StreakState copyWith({
    int? current,
    int? best,
    String? lastActive,
    int? shields,
    String? runStart,
    bool clearRunStart = false,
  }) {
    return StreakState(
      current: current ?? this.current,
      best: best ?? this.best,
      lastActive: lastActive ?? this.lastActive,
      shields: shields ?? this.shields,
      runStart: clearRunStart ? null : (runStart ?? this.runStart),
    );
  }
}

/// Chốt chuỗi khi mở app ngày [today]: lỡ ngày thì dùng khiên giữ
/// chuỗi, không đủ khiên thì chuỗi về 0 (giữ kỷ lục). Đồng hồ chỉnh
/// lùi (today < last_active) thì không đổi gì.
StreakState settleStreak(StreakState state, String today) {
  final last = state.lastActive;
  if (last == null) return state;
  final gap = dayGap(last, today);
  if (gap <= 1) return state; // liên tiếp hoặc đồng hồ lùi (gap < 0).
  final missed = gap - 1;
  if (state.shields >= missed) {
    return state.copyWith(shields: state.shields - missed);
  }
  return state.copyWith(current: 0, clearRunStart: true);
}

/// Đánh dấu hôm nay có hoạt động (≥ 5 câu). Đã tính hôm nay rồi thì
/// không làm gì. Mỗi lần chuỗi chạm bội số 7 thì +1 khiên (tối đa 1).
StreakState markActive(StreakState state, String today) {
  if (state.lastActive == today) return state;
  final current = state.current + 1;
  var shields = state.shields;
  if (current % 7 == 0 && shields < 1) shields = 1;
  return state.copyWith(
    current: current,
    best: current > state.best ? current : state.best,
    lastActive: today,
    shields: shields,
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
