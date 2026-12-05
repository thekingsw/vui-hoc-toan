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

  group('chuỗi ngày cơ chế mới (2026-12-05)', () {
    test('markPracticeDay: ngày đầu tiên +1, kỷ lục 1, run_start hôm nay', () {
      const s = StreakState();
      final out = markPracticeDay(s, '2026-11-29');
      expect(out.current, 1);
      expect(out.best, 1);
      expect(out.lastActive, '2026-11-29');
      expect(out.runStart, '2026-11-29');
      expect(out.cycle, 0);
    });

    test('markPracticeDay: đã tính hôm nay thì không cộng nữa', () {
      const s = StreakState(
          current: 3,
          best: 3,
          lastActive: '2026-11-29',
          runStart: '2026-11-27');
      final out = markPracticeDay(s, '2026-11-29');
      expect(out.current, 3);
      expect(out.best, 3);
    });

    test('markPracticeDay: nghỉ nhiều ngày không trừ, học lại cộng tiếp', () {
      const s = StreakState(
          current: 5,
          best: 5,
          lastActive: '2026-11-20',
          runStart: '2026-11-16');
      // Nghỉ 9 ngày (21–29) rồi luyện tập ngày 30: vẫn cộng tiếp 5 → 6.
      final out = markPracticeDay(s, '2026-11-30');
      expect(out.current, 6);
      expect(out.best, 6);
      expect(out.runStart, '2026-11-16');
    });

    test('markPracticeDay: sang tháng mới không reset', () {
      const s = StreakState(
          current: 12,
          best: 12,
          lastActive: '2026-11-30',
          runStart: '2026-11-19');
      final out = markPracticeDay(s, '2026-12-01');
      expect(out.current, 13);
      expect(out.best, 13);
      expect(out.runStart, '2026-11-19');
    });

    test('markPracticeDay: kỷ lục giữ khi current chưa vượt', () {
      const s = StreakState(
          current: 2,
          best: 9,
          lastActive: '2026-11-28',
          runStart: '2026-11-27');
      final out = markPracticeDay(s, '2026-11-29');
      expect(out.current, 3);
      expect(out.best, 9);
    });

    test('resetStreakCycle: về 0, chu kỳ +1, giữ lastActive', () {
      const s = StreakState(
          current: 30,
          best: 30,
          lastActive: '2026-12-05',
          runStart: '2026-11-06',
          cycle: 2);
      final out = resetStreakCycle(s);
      expect(out.current, 0);
      expect(out.best, 0);
      expect(out.cycle, 3);
      expect(out.lastActive, '2026-12-05');
      expect(out.runStart, isNull);
      // Cùng ngày luyện tiếp không tính vào chu kỳ mới.
      final again = markPracticeDay(out, '2026-12-05');
      expect(again.current, 0);
      // Ngày hôm sau mới bắt đầu cộng chu kỳ mới.
      final next = markPracticeDay(out, '2026-12-06');
      expect(next.current, 1);
      expect(next.best, 1);
      expect(next.cycle, 3);
    });

    test('mốc thưởng chuỗi', () {
      expect(streakRewardFor(3), 20);
      expect(streakRewardFor(7), 50);
      expect(streakRewardFor(14), 100);
      expect(streakRewardFor(30), 200);
      expect(streakRewardFor(4), 0);
    });

    test('khóa thưởng theo chu kỳ: mỗi mốc 1 lần/chu kỳ', () {
      expect(streakCycleRewardKey(0, 3), 'streak:c0:m3');
      expect(streakCycleRewardKey(1, 3), 'streak:c1:m3');
      // Khóa khác chu kỳ → chu kỳ mới nhận lại được; cùng chu kỳ
      // trùng khóa → reward_log chống nhận lặp.
      expect(streakCycleRewardKey(0, 30),
          isNot(streakCycleRewardKey(1, 30)));
    });

    test('mẫu khóa tháng cũ (chuyển dữ liệu)', () {
      expect(legacyStreakRewardPattern(3), 'streak:m3:%');
      expect(legacyStreakRewardPattern(30), 'streak:m30:%');
    });
  });

  group('mốc + rương streak', () {
    test('nextMilestone', () {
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
