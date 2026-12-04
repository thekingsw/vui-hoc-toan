import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/quest_logic.dart';
import 'package:toan_lop_5/services/quest_service.dart';

void main() {
  group('pickDailyQuests', () {
    test('ổn định theo ngày: cùng đầu vào cho cùng kết quả', () {
      final a = pickDailyQuests(
          date: '2026-11-29',
          dueReviewCount: 5,
          weakSkill: 'phan_so',
          hasUnviewedLesson: true);
      final b = pickDailyQuests(
          date: '2026-11-29',
          dueReviewCount: 5,
          weakSkill: 'phan_so',
          hasUnviewedLesson: true);
      expect(a.map((q) => q.id).toList(), b.map((q) => q.id).toList());
    });

    test('luôn 3 nhiệm vụ khác nhau', () {
      for (final date in ['2026-11-29', '2026-11-30', '2026-12-01']) {
        for (final due in [0, 2, 3, 10, 25]) {
          for (final weak in [null, 'phan_so']) {
            for (final unviewed in [true, false]) {
              final qs = pickDailyQuests(
                  date: date,
                  dueReviewCount: due,
                  weakSkill: weak,
                  hasUnviewedLesson: unviewed);
              expect(qs.length, 3, reason: '$date due=$due weak=$weak');
              expect(qs.map((q) => q.id).toSet().length, 3);
            }
          }
        }
      }
    });

    test('ô A: đến hạn ≥ 3 thì review_due với mục tiêu min(10, đến hạn)', () {
      final q3 = pickDailyQuests(
          date: '2026-11-29',
          dueReviewCount: 3,
          weakSkill: null,
          hasUnviewedLesson: true);
      expect(q3[0].id, 'review_due');
      expect(q3[0].target, 3);
      final q25 = pickDailyQuests(
          date: '2026-11-29',
          dueReviewCount: 25,
          weakSkill: null,
          hasUnviewedLesson: true);
      expect(q25[0].target, 10);
    });

    test('ô A: đến hạn < 3 thì practice_one', () {
      final qs = pickDailyQuests(
          date: '2026-11-29',
          dueReviewCount: 2,
          weakSkill: null,
          hasUnviewedLesson: true);
      expect(qs[0].id, 'practice_one');
    });

    test('hết bài chưa xem thì không có new_lesson', () {
      for (final date in ['2026-11-29', '2026-11-30', '2026-12-01', '2026-12-02']) {
        final qs = pickDailyQuests(
            date: date,
            dueReviewCount: 0,
            weakSkill: null,
            hasUnviewedLesson: false);
        expect(qs.any((q) => q.id == 'new_lesson'), isFalse);
      }
    });

    test('weak_skill chốt kỹ năng vào extra, mục tiêu 5', () {
      final qs = pickDailyQuests(
          date: '2026-11-29',
          dueReviewCount: 0,
          weakSkill: 'so_thap_phan',
          hasUnviewedLesson: true);
      final w = qs.firstWhere((q) => q.id == 'weak_skill');
      expect(w.target, 5);
      expect(w.extra, 'so_thap_phan');
    });
  });

  group('settleStreak / markActive (luật rương mốc 2026-12-04)', () {
    test('ngày liên tiếp giữ nguyên', () {
      const s = StreakState(
          current: 5,
          best: 5,
          lastActive: '2026-11-28',
          runStart: '2026-11-24',
          month: '2026-11');
      final out = settleStreak(s, '2026-11-29');
      expect(out.current, 5);
    });

    test('nghỉ 1–2 ngày liên tiếp: chuỗi giữ nguyên', () {
      const s = StreakState(
          current: 5,
          best: 5,
          lastActive: '2026-11-26',
          runStart: '2026-11-22',
          month: '2026-11');
      // Nghỉ 27, 28 → mở app ngày 29 (nghỉ 2 ngày).
      final out = settleStreak(s, '2026-11-29');
      expect(out.current, 5);
      expect(out.missedDays, 2);
      expect(out.runStart, '2026-11-22');
    });

    test('nghỉ 3 ngày liên tiếp: lùi về mốc trước (5 → 3)', () {
      const s = StreakState(
          current: 5,
          best: 9,
          lastActive: '2026-11-25',
          runStart: '2026-11-21',
          month: '2026-11');
      // Nghỉ 26, 27, 28 → mở app ngày 29.
      final out = settleStreak(s, '2026-11-29');
      expect(out.current, 3);
      expect(out.best, 9);
      expect(out.runStart, '2026-11-21');
    });

    test('nghỉ 6 ngày liên tiếp: về 0 (5 → 3 → 0)', () {
      const s = StreakState(
          current: 5,
          best: 9,
          lastActive: '2026-11-22',
          runStart: '2026-11-18',
          month: '2026-11');
      // Nghỉ 23–28 (6 ngày) → mở app ngày 29.
      final out = settleStreak(s, '2026-11-29');
      expect(out.current, 0);
      expect(out.best, 9);
      expect(out.runStart, isNull);
    });

    test('chốt nhiều lần không lùi lặp (missedDays đã lưu)', () {
      const s = StreakState(
          current: 5,
          best: 5,
          lastActive: '2026-11-25',
          runStart: '2026-11-21',
          month: '2026-11');
      final day29 = settleStreak(s, '2026-11-29'); // nghỉ 3 → về 3
      expect(day29.current, 3);
      // Ngày 30 vẫn chưa học: nghỉ 4 ngày, chưa đủ 6 để lùi tiếp.
      final day30 = settleStreak(day29, '2026-11-30');
      expect(day30.current, 3);
      // Ngày 01/12 sang tháng mới → reset (kiểm tra riêng ở ca tháng).
    });

    test('sang tháng mới: chuỗi reset về 0, giữ kỷ lục', () {
      const s = StreakState(
          current: 12,
          best: 12,
          lastActive: '2026-11-30',
          runStart: '2026-11-19',
          month: '2026-11');
      final out = settleStreak(s, '2026-12-01');
      expect(out.current, 0);
      expect(out.best, 12);
      expect(out.month, '2026-12');
      expect(out.runStart, isNull);
    });

    test('dữ liệu cũ chưa có month: suy tháng từ last_active', () {
      const s = StreakState(
          current: 12,
          best: 12,
          lastActive: '2026-11-30',
          runStart: '2026-11-19');
      final out = settleStreak(s, '2026-12-01');
      expect(out.current, 0);
      expect(out.month, '2026-12');
    });

    test('đồng hồ chỉnh lùi: không đổi gì', () {
      const s = StreakState(
          current: 5,
          best: 5,
          lastActive: '2026-11-29',
          runStart: '2026-11-25',
          month: '2026-11');
      final out = settleStreak(s, '2026-11-28');
      expect(out.current, 5);
      expect(out.lastActive, '2026-11-29');
    });

    test('markActive: ngày mới +1, cập nhật kỷ lục và run_start', () {
      const s = StreakState();
      final out = markActive(s, '2026-11-29');
      expect(out.current, 1);
      expect(out.best, 1);
      expect(out.lastActive, '2026-11-29');
      expect(out.runStart, '2026-11-29');
      expect(out.month, '2026-11');
    });

    test('markActive: đã tính hôm nay thì không cộng nữa', () {
      const s = StreakState(
          current: 3,
          best: 3,
          lastActive: '2026-11-29',
          runStart: '2026-11-27',
          month: '2026-11');
      final out = markActive(s, '2026-11-29');
      expect(out.current, 3);
    });

    test('markActive: học lại sau khi nghỉ thì missedDays về 0', () {
      const s = StreakState(
          current: 5,
          best: 5,
          lastActive: '2026-11-26',
          runStart: '2026-11-22',
          month: '2026-11',
          missedDays: 2);
      final out = markActive(s, '2026-11-29');
      expect(out.current, 6);
      expect(out.missedDays, 0);
    });

    test('markActive: sang tháng mới bắt đầu chuỗi từ 1', () {
      const s = StreakState(
          current: 12,
          best: 12,
          lastActive: '2026-11-30',
          runStart: '2026-11-19',
          month: '2026-11');
      final out = markActive(s, '2026-12-01');
      expect(out.current, 1);
      expect(out.best, 12);
      expect(out.month, '2026-12');
      expect(out.runStart, '2026-12-01');
    });

    test('mốc thưởng chuỗi', () {
      expect(streakRewardFor(3), 20);
      expect(streakRewardFor(7), 50);
      expect(streakRewardFor(14), 100);
      expect(streakRewardFor(30), 200);
      expect(streakRewardFor(4), 0);
    });

    test('khóa thưởng theo tháng: mỗi mốc 1 lần/tháng', () {
      expect(streakRewardKey(3, '2026-11'), 'streak:m3:2026-11');
      expect(streakRewardKey(3, '2026-12'), 'streak:m3:2026-12');
      // Khóa khác tháng → tháng mới nhận lại được; cùng tháng
      // trùng khóa → reward_log chống nhận lặp.
      expect(streakRewardKey(7, '2026-11'),
          isNot(streakRewardKey(7, '2026-12')));
    });
  });

  group('mốc + rương streak', () {
    test('previousMilestone / nextMilestone', () {
      expect(previousMilestone(0), 0);
      expect(previousMilestone(3), 0);
      expect(previousMilestone(5), 3);
      expect(previousMilestone(7), 3);
      expect(previousMilestone(8), 7);
      expect(previousMilestone(30), 14);
      expect(previousMilestone(31), 30);
      expect(nextMilestone(0), 3);
      expect(nextMilestone(3), 7);
      expect(nextMilestone(5), 7);
      expect(nextMilestone(29), 30);
      expect(nextMilestone(30), isNull);
    });

    test('tên + ảnh rương theo mốc', () {
      expect(streakChestName(3), 'Rương Đồng');
      expect(streakChestName(7), 'Rương Bạc');
      expect(streakChestName(14), 'Rương Vàng');
      expect(streakChestName(30), 'Rương Kim Cương');
      expect(streakChestAsset(3), 'assets/images/streak/chest_bronze.webp');
      expect(streakChestAsset(7, open: true),
          'assets/images/streak/chest_silver_open.webp');
      expect(streakChestAsset(14), 'assets/images/streak/chest_gold.webp');
      expect(streakChestAsset(30, open: true),
          'assets/images/streak/chest_diamond_open.webp');
    });

    test('milestoneSlotFraction / streakProgressFraction (giãn đều mốc)',
        () {
      // 4 mốc giãn đều: giữa mỗi ô 1/4.
      expect(milestoneSlotFraction(0, 4), closeTo(0.125, 1e-9));
      expect(milestoneSlotFraction(1, 4), closeTo(0.375, 1e-9));
      expect(milestoneSlotFraction(2, 4), closeTo(0.625, 1e-9));
      expect(milestoneSlotFraction(3, 4), closeTo(0.875, 1e-9));
      expect(milestoneSlotFraction(0, 0), 0.0); // count lạ → 0.

      // Ngọn lửa: 0 ngày ở đầu thanh.
      expect(streakProgressFraction(0), 0.0);
      expect(streakProgressFraction(-2), 0.0); // kẹp sàn.
      // Đạt đúng ngày mốc → đứng đúng mốc đó.
      expect(streakProgressFraction(3), closeTo(0.125, 1e-9));
      expect(streakProgressFraction(7), closeTo(0.375, 1e-9));
      expect(streakProgressFraction(14), closeTo(0.625, 1e-9));
      expect(streakProgressFraction(30), closeTo(0.875, 1e-9));
      // Giữa 2 mốc: nội suy theo tỉ lệ ngày.
      // 5 ngày: giữa mốc 3 (0.125) và 7 (0.375), đi 2/4 đoạn.
      expect(streakProgressFraction(5), closeTo(0.25, 1e-9));
      // 1 ngày: từ đầu thanh tới mốc 3, đi 1/3 đoạn.
      expect(streakProgressFraction(1), closeTo(0.125 / 3, 1e-9));
      // 22 ngày: giữa mốc 14 (0.625) và 30 (0.875), đi 8/16 đoạn.
      expect(streakProgressFraction(22), closeTo(0.75, 1e-9));
      // Quá mốc cuối: đứng ở mốc cuối.
      expect(streakProgressFraction(31), closeTo(0.875, 1e-9));
      expect(streakProgressFraction(365), closeTo(0.875, 1e-9));
    });

    test('monthOf', () {
      expect(monthOf('2026-11-29'), '2026-11');
      expect(monthOf('2026-01-05'), '2026-01');
    });
  });

  group('dayGap / todayString', () {
    test('khoảng cách ngày qua tháng', () {
      expect(dayGap('2026-11-30', '2026-12-02'), 2);
      expect(dayGap('2026-12-02', '2026-11-30'), -2);
    });
    test('định dạng ngày', () {
      expect(todayString(DateTime(2026, 1, 5)), '2026-01-05');
    });
  });

  group('DayTracker', () {
    test('lần đầu true, cùng ngày false, qua ngày mới true', () {
      final t = DayTracker();
      expect(t.dayChanged(DateTime(2026, 11, 29, 23, 59)), isTrue);
      expect(t.dayChanged(DateTime(2026, 11, 29, 23, 59)), isFalse);
      expect(t.dayChanged(DateTime(2026, 11, 30, 0, 1)), isTrue);
      expect(t.dayChanged(DateTime(2026, 11, 30, 8, 0)), isFalse);
    });
  });

  group('unfinishedQuestCount', () {
    QuestView q({required int progress, required int target, bool claimed = false}) =>
        QuestView(
          id: 'practice_one',
          target: target,
          progress: progress,
          extra: null,
          claimed: claimed,
        );

    test('đếm nhiệm vụ chưa đạt mục tiêu', () {
      expect(
        unfinishedQuestCount([
          q(progress: 0, target: 1),
          q(progress: 2, target: 5),
          q(progress: 5, target: 5),
        ]),
        2,
      );
    });

    test('xong chờ nhận xu (claimable) không tính là chưa xong', () {
      expect(
        unfinishedQuestCount([
          q(progress: 5, target: 5),
          q(progress: 5, target: 5, claimed: true),
        ]),
        0,
      );
    });

    test('danh sách rỗng → 0', () {
      expect(unfinishedQuestCount(const []), 0);
    });
  });
}
