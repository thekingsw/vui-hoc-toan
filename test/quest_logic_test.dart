import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/quest_logic.dart';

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

  group('settleStreak / markActive', () {
    test('ngày liên tiếp giữ nguyên', () {
      const s = StreakState(
          current: 5, best: 5, lastActive: '2026-11-28', runStart: '2026-11-24');
      final out = settleStreak(s, '2026-11-29');
      expect(out.current, 5);
      expect(out.shields, 0);
    });

    test('lỡ 1 ngày, không khiên: chuỗi về 0, giữ kỷ lục', () {
      const s = StreakState(
          current: 5, best: 9, lastActive: '2026-11-27', runStart: '2026-11-23');
      final out = settleStreak(s, '2026-11-29');
      expect(out.current, 0);
      expect(out.best, 9);
      expect(out.runStart, isNull);
    });

    test('lỡ 1 ngày, có khiên: trừ khiên, giữ chuỗi', () {
      const s = StreakState(
          current: 5,
          best: 5,
          lastActive: '2026-11-27',
          shields: 1,
          runStart: '2026-11-23');
      final out = settleStreak(s, '2026-11-29');
      expect(out.current, 5);
      expect(out.shields, 0);
    });

    test('lỡ 2 ngày, 1 khiên không đủ: chuỗi về 0', () {
      const s = StreakState(
          current: 5,
          best: 5,
          lastActive: '2026-11-26',
          shields: 1,
          runStart: '2026-11-22');
      final out = settleStreak(s, '2026-11-29');
      expect(out.current, 0);
    });

    test('đồng hồ chỉnh lùi: không đổi gì', () {
      const s = StreakState(
          current: 5, best: 5, lastActive: '2026-11-29', runStart: '2026-11-25');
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
    });

    test('markActive: đã tính hôm nay thì không cộng nữa', () {
      const s = StreakState(
          current: 3, best: 3, lastActive: '2026-11-29', runStart: '2026-11-27');
      final out = markActive(s, '2026-11-29');
      expect(out.current, 3);
    });

    test('khiên +1 khi chuỗi chạm 7, tối đa 1', () {
      const s = StreakState(
          current: 6, best: 6, lastActive: '2026-11-28', runStart: '2026-11-23');
      final out = markActive(s, '2026-11-29');
      expect(out.current, 7);
      expect(out.shields, 1);
      const s2 = StreakState(
          current: 13,
          best: 13,
          lastActive: '2026-11-28',
          shields: 1,
          runStart: '2026-11-16');
      final out2 = markActive(s2, '2026-11-29');
      expect(out2.current, 14);
      expect(out2.shields, 1);
    });

    test('mốc thưởng chuỗi', () {
      expect(streakRewardFor(3), 20);
      expect(streakRewardFor(7), 50);
      expect(streakRewardFor(14), 100);
      expect(streakRewardFor(30), 200);
      expect(streakRewardFor(4), 0);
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
}
