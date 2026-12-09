import 'database_service.dart';
import 'quest_logic.dart';
import 'review_logic.dart';
import 'skill_logic.dart';

/// Một nhiệm vụ ngày đã chốt kèm tiến độ (cho giao diện).
class QuestView {
  const QuestView({
    required this.id,
    required this.target,
    required this.progress,
    required this.extra,
    required this.claimed,
  });

  final String id;
  final int target;
  final int progress;
  final String? extra;
  final bool claimed;

  bool get done => progress >= target;
  bool get claimable => done && !claimed;

  /// Tên hiển thị (DESIGN F2.3 — đúng chữ).
  String get title => switch (id) {
        'review_due' => 'Ôn $target câu cũ',
        'practice_one' => 'Làm 1 lượt Luyện tập',
        'combo3' => 'Đúng 3 câu liền nhau',
        'new_lesson' => 'Học 1 bài mới',
        'weak_skill' => 'Luyện «${prettySkill(extra ?? '')}» 5 câu',
        'answer_any' => 'Làm 10 câu bất kỳ',
        _ => id,
      };
}

/// Tên kỹ năng hiển thị từ mã kỹ năng (13 mã chuẩn ra tiếng Việt
/// có dấu qua [prettySkillName] — khớp skills.json).
String prettySkill(String tag) => prettySkillName(tag.replaceAll('-', '_'));

/// Số nhiệm vụ hôm nay chưa hoàn thành (chưa đạt mục tiêu) — để
/// hiện badge số trên ô Nhiệm vụ ở dock. Nhiệm vụ đã xong chờ
/// nhận xu (claimable) không tính vào số này.
int unfinishedQuestCount(List<QuestView> quests) =>
    quests.where((q) => !q.done).length;

/// Kết quả chốt ngày khi mở app (để linh vật nói đúng câu).
class DayStartInfo {
  const DayStartInfo({this.streakBroken = false, this.streakDropped = false});

  /// Chuỗi về 0 (nghỉ quá lâu hoặc sang tháng mới).
  final bool streakBroken;

  /// Chuỗi lùi về mốc trước (nghỉ 3 ngày liên tiếp) nhưng chưa về 0.
  final bool streakDropped;
}

/// Dịch vụ nhiệm vụ ngày + chuỗi ngày (SPEC F2). Mọi xu đi qua
/// `claimReward` với khóa chống nhận lặp.
class QuestService {
  QuestService(this._db);

  final AppDatabase _db;

  int? _pendingMilestone;

  /// Mốc chuỗi vừa chạm (3/7/14/30) chưa hiển thị — đọc xong thì xóa.
  int? consumeMilestone() {
    final m = _pendingMilestone;
    _pendingMilestone = null;
    return m;
  }

  String get _today => todayString(DateTime.now());

  Future<StreakState> streakState() => streakStateFor(null);

  /// Đọc chuỗi ngày của một hồ sơ (góc phụ huynh xem bé khác —
  /// chỉ đọc, không chốt lại chuỗi).
  Future<StreakState> streakStateFor(int? profileId) async {
    final row = await _db.streakRow(profileId: profileId);
    if (row == null) return const StreakState();
    return StreakState(
      current: (row['current'] as int?) ?? 0,
      best: (row['best'] as int?) ?? 0,
      lastActive: row['last_active'] as String?,
      shields: (row['shields'] as int?) ?? 0,
      runStart: row['run_start'] as String?,
      month: row['month'] as String?,
      missedDays: (row['missed_days'] as int?) ?? 0,
      cycle: (row['cycle'] as int?) ?? 0,
    );
  }

  Future<void> _saveStreak(StreakState s) => _db.saveStreakRow(
        current: s.current,
        best: s.best,
        lastActive: s.lastActive,
        shields: s.shields,
        runStart: s.runStart,
        month: s.month,
        missedDays: s.missedDays,
        cycle: s.cycle,
      );

  /// Gọi lần mở app đầu tiên trong ngày: chốt 3 nhiệm vụ nếu chưa
  /// có. Chuỗi ngày theo cơ chế mới không chốt gì khi mở app (nghỉ
  /// bao lâu cũng giữ nguyên — chỉ tính khi hoàn thành lượt Luyện
  /// tập, xem [onPracticeDone]). An toàn khi gọi nhiều lần.
  Future<DayStartInfo> ensureToday() async {
    final today = _today;
    const info = DayStartInfo();
    // Chốt đúng hồ sơ lúc bắt đầu: bé đổi hồ sơ giữa chừng không
    // làm nhiệm vụ của bé này tính theo số liệu của bé kia.
    final pid = _db.activeProfileId;

    final existing = await _db.questsForDate(today, profileId: pid);
    if (existing.isEmpty) {
      final due = await _db.dueReviewCount();
      final stats = await _db.skillStats(profileId: pid);
      final weak = weakestSkill(stats);
      final unviewed = await _db.hasUnviewedLesson();
      final defs = pickDailyQuests(
        date: today,
        dueReviewCount: due,
        weakSkill: weak?.skill,
        hasUnviewedLesson: unviewed,
      );
      for (final def in defs) {
        await _db.insertQuest(today, def.id, def.target, def.extra,
            profileId: pid);
      }
    } else {
      // Tự sửa nhiệm vụ weak_skill đã chốt với kỹ năng ngoài
      // chương trình lớp của bé (vụ Q lớp 3 bị giao «Số thập
      // phân» 09/12/2026): đổi sang kỹ năng yếu nhất đúng lớp,
      // không có thì bỏ nhiệm vụ đó.
      final profile = await _db.profileById(pid);
      final allowed = skillsForGrade(profile?.grade ?? 5);
      for (final row in existing) {
        if (row['quest_id'] != 'weak_skill') continue;
        final extra = row['extra'] as String?;
        if (extra != null && allowed.contains(skillForTag(extra))) {
          continue;
        }
        final weak = weakestSkill(await _db.skillStats(profileId: pid));
        if (weak != null) {
          await _db.updateQuestExtra(today, 'weak_skill', weak.skill,
              profileId: pid);
        } else {
          await _db.deleteQuest(today, 'weak_skill', profileId: pid);
        }
      }
    }
    return info;
  }

  Future<List<QuestView>> todayQuests() => todayQuestsFor(null);

  /// Đọc nhiệm vụ hôm nay của một hồ sơ (góc phụ huynh xem bé
  /// khác — chỉ đọc, không chốt nhiệm vụ mới).
  Future<List<QuestView>> todayQuestsFor(int? profileId) async {
    final rows = await _db.questsForDate(_today, profileId: profileId);
    return rows
        .map((r) => QuestView(
              id: r['quest_id'] as String,
              target: (r['target'] as int?) ?? 0,
              progress: (r['progress'] as int?) ?? 0,
              extra: r['extra'] as String?,
              claimed: ((r['claimed'] as int?) ?? 0) == 1,
            ))
        .toList();
  }

  /// Sau mỗi `db.logAnswer` (Luyện tập / Ôn lại / Quiz — không thi thử).
  Future<void> onAnswer({
    required bool ok,
    required int comboAfter,
    required String? skill,
    required String mode,
  }) async {
    final today = _today;
    final answers = await _db.bumpDailyAnswers(today);

    final quests = await todayQuests();
    for (final q in quests) {
      if (q.claimed || q.done) continue;
      switch (q.id) {
        case 'review_due':
          if (mode == 'review') {
            await _db.setQuestProgress(today, q.id, q.progress + 1);
          }
        case 'weak_skill':
          // So theo nhóm kỹ năng đã chuẩn hóa (07/12/2026, vụ P):
          // extra có thể là tag thô cũ ("so_sanh_so_thap_phan") còn
          // skill là tag đầu của câu vừa trả lời — so chuỗi thô thì
          // không bao giờ khớp, nhiệm vụ không bao giờ tăng tiến độ
          // dù bé làm đúng bài được giao.
          if (skill != null &&
              q.extra != null &&
              skillForTag(skill) == skillForTag(q.extra!)) {
            await _db.setQuestProgress(today, q.id, q.progress + 1);
          }
        case 'combo3':
          if (comboAfter > q.progress) {
            await _db.setQuestProgress(today, q.id, comboAfter);
          }
        case 'answer_any':
          await _db.setQuestProgress(today, q.id, answers);
      }
    }
  }

  /// Hoàn thành 1 lượt Luyện tập (10 câu): tính 1 ngày chuỗi theo
  /// cơ chế mới (mỗi ngày tối đa 1), nhận xu khi chạm mốc, đạt mốc
  /// 30 nhận thưởng xong thì bắt đầu chu kỳ mới.
  Future<void> onPracticeDone() async {
    final today = _today;
    await _db.setQuestProgress(today, 'practice_one', 1);

    final before = await streakState();
    final after = markPracticeDay(before, today);
    if (after.current == before.current) return; // hôm nay đã tính.
    await _saveStreak(after);

    // Mốc vừa chạm (dữ liệu cũ có thể đã vượt 30 — coi như chạm 30).
    final milestone = after.current >= 30 ? 30 : after.current;
    final reward = streakRewardFor(milestone);
    if (reward <= 0) return;

    // Chuyển dữ liệu cũ: mốc đã nhận theo khóa tháng cũ (luật cũ)
    // coi như đã nhận trong chu kỳ đầu — không nhận trùng.
    var alreadyClaimed = false;
    if (after.cycle == 0) {
      alreadyClaimed =
          await _db.countRewardsLike(legacyStreakRewardPattern(milestone)) >
              0;
    }
    if (!alreadyClaimed) {
      final claimed = await _db.claimReward(
          streakCycleRewardKey(after.cycle, milestone), reward);
      if (claimed) _pendingMilestone = milestone;
    }

    // Đạt mốc 30 (dù vừa nhận hay đã nhận từ trước) → chu kỳ mới.
    if (milestone == 30) {
      await _saveStreak(resetStreakCycle(after));
    }
  }

  Future<void> onLessonViewed() async {
    await _db.setQuestProgress(_today, 'new_lesson', 1);
  }

  /// Bé chạm thẻ để nhận: 10 xu/nhiệm vụ, xong cả 3 thêm 20 xu.
  /// Trả về (số xu vừa nhận, vừa xong cả 3 hay không).
  Future<(int, bool)> claim(String questId) async {
    final today = _today;
    final quests = await todayQuests();
    final q = quests.where((e) => e.id == questId).firstOrNull;
    if (q == null || !q.claimable) return (0, false);
    final got = await _db.claimReward('daily:$today:$questId', 10);
    await _db.markQuestClaimed(today, questId);
    var coins = got ? 10 : 0;

    final after = await todayQuests();
    final allClaimed = after.every((e) => e.claimed);
    var allDone = false;
    if (allClaimed) {
      final bonus = await _db.claimReward('daily:$today:all', 20);
      if (bonus) {
        coins += 20;
        allDone = true;
      }
    }
    return (coins, allDone);
  }
}
