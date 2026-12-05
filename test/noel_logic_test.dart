import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/minigame/noel_logic.dart';

void main() {
  group('makeNoelQuestion mức 0 (không nhớ, kết quả ≤ 10)', () {
    test('mọi câu: đáp án đúng, kết quả 1..10, 4 lựa chọn khác nhau', () {
      final rng = Random(42);
      for (var i = 0; i < 300; i++) {
        final q = makeNoelQuestion(0, rng);
        expect(q.answer, q.isAdd ? q.a + q.b : q.a - q.b);
        expect(q.answer, inInclusiveRange(1, 10));
        expect(q.a, inInclusiveRange(1, 10));
        expect(q.b, inInclusiveRange(1, 10));
        expect(q.choices.length, 4);
        expect(q.choices.toSet().length, 4);
        expect(q.choices, contains(q.answer));
        for (final c in q.choices) {
          expect(c, inInclusiveRange(0, 20));
        }
      }
    });
  });

  group('makeNoelQuestion mức 1 (cộng có nhớ tới 20)', () {
    test('luôn là phép cộng có nhớ, tổng 11..20', () {
      final rng = Random(7);
      for (var i = 0; i < 300; i++) {
        final q = makeNoelQuestion(1, rng);
        expect(q.isAdd, isTrue);
        expect(q.answer, q.a + q.b);
        expect(q.answer, inInclusiveRange(11, 20));
        // Có nhớ: hàng đơn vị của hai số cộng lại ≥ 10.
        expect((q.a % 10) + (q.b % 10), greaterThanOrEqualTo(10));
        expect(q.choices.toSet().length, 4);
        expect(q.choices, contains(q.answer));
      }
    });
  });

  group('makeNoelQuestion mức 2 (trừ có nhớ trong 20)', () {
    test('luôn là phép trừ phải mượn, số bị trừ 11..18', () {
      final rng = Random(99);
      for (var i = 0; i < 300; i++) {
        final q = makeNoelQuestion(2, rng);
        expect(q.isAdd, isFalse);
        expect(q.answer, q.a - q.b);
        expect(q.a, inInclusiveRange(11, 18));
        // Có nhớ (mượn): hàng đơn vị số bị trừ < số trừ.
        expect(q.a % 10, lessThan(q.b));
        expect(q.answer, inInclusiveRange(1, 20));
        expect(q.choices.toSet().length, 4);
        expect(q.choices, contains(q.answer));
      }
    });
  });

  group('noelDistractors', () {
    test('3 số khác nhau, khác đáp án, trong 0..20, gần đáp án', () {
      final rng = Random(1);
      for (var answer = 0; answer <= 20; answer++) {
        final d = noelDistractors(answer, 15, 7, false, rng);
        expect(d.length, 3);
        expect(d.toSet().length, 3);
        expect(d, isNot(contains(answer)));
        for (final v in d) {
          expect(v, inInclusiveRange(0, 20));
        }
      }
    });
  });

  group('nhịp lượt chơi', () {
    test('mức khó tăng theo thời gian: 0–10s mức 0, 10–35s mức 1, 35–60s mức 2',
        () {
      expect(noelLevelForElapsed(0), 0);
      expect(noelLevelForElapsed(9.9), 0);
      expect(noelLevelForElapsed(10), 1);
      expect(noelLevelForElapsed(34.9), 1);
      expect(noelLevelForElapsed(35), 2);
      expect(noelLevelForElapsed(60), 2);
    });

    test('thời gian rơi giảm dần từ ~3,2s xuống ~2,1s ở bậc 0', () {
      expect(noelFallSeconds(0), closeTo(3.2, 0.01));
      expect(noelFallSeconds(60), closeTo(2.1, 0.01));
      expect(noelFallSeconds(30), closeTo(2.65, 0.01));
      expect(noelFallSeconds(120), closeTo(2.1, 0.01)); // kẹp trần
    });

    test('bậc khó chia thời gian rơi cho (1 + 0,1 × bậc)', () {
      // Bậc 1: nhanh hơn ~9% (chia 1,1).
      expect(noelFallSeconds(0, difficultyLevel: 1), closeTo(3.2 / 1.1, 0.01));
      expect(noelFallSeconds(60, difficultyLevel: 1), closeTo(2.1 / 1.1, 0.01));
      // Bậc 5 (tối đa): chia 1,5.
      expect(noelFallSeconds(0, difficultyLevel: 5), closeTo(3.2 / 1.5, 0.01));
      expect(noelFallSeconds(60, difficultyLevel: 5), closeTo(2.1 / 1.5, 0.01));
      // Bậc ngoài khoảng bị kẹp về 0..5.
      expect(noelFallSeconds(0, difficultyLevel: 99), closeTo(3.2 / 1.5, 0.01));
      expect(noelFallSeconds(0, difficultyLevel: -2), closeTo(3.2, 0.01));
    });
  });

  group('độ khó tăng dần theo ván', () {
    test('ván đạt ≥ 5 xu: chuỗi +1, bậc giữ nguyên', () {
      final r = nextNoelDifficulty(
          const NoelDifficultyState(streak: 2, level: 1), 5);
      expect(r.state.streak, 3);
      expect(r.state.level, 1);
      expect(r.leveledUp, isFalse);
    });

    test('đủ 5 ván liên tục đạt: lên 1 bậc, chuỗi về 0', () {
      final r = nextNoelDifficulty(
          const NoelDifficultyState(streak: 4, level: 1), 7);
      expect(r.state.streak, 0);
      expect(r.state.level, 2);
      expect(r.leveledUp, isTrue);
    });

    test('ván không đạt 5 xu: chuỗi về 0, bậc giữ nguyên', () {
      final r = nextNoelDifficulty(
          const NoelDifficultyState(streak: 3, level: 2), 4);
      expect(r.state.streak, 0);
      expect(r.state.level, 2);
      expect(r.leveledUp, isFalse);
    });

    test('bậc không vượt 5: ở bậc 5 đủ chuỗi thì chuỗi về 0, không báo lên bậc',
        () {
      final r = nextNoelDifficulty(
          const NoelDifficultyState(streak: 4, level: 5), 9);
      expect(r.state.streak, 0);
      expect(r.state.level, 5);
      expect(r.leveledUp, isFalse);
    });

    test('5 ván liên tục đạt từ bậc 0: lên bậc 1 đúng ở ván thứ 5', () {
      var s = const NoelDifficultyState();
      for (var i = 1; i <= 4; i++) {
        final r = nextNoelDifficulty(s, 5);
        s = r.state;
        expect(s.streak, i);
        expect(s.level, 0);
        expect(r.leveledUp, isFalse);
      }
      final r5 = nextNoelDifficulty(s, 6);
      expect(r5.state.streak, 0);
      expect(r5.state.level, 1);
      expect(r5.leveledUp, isTrue);
    });

    test('xu âm hoặc 0 coi như không đạt', () {
      final r = nextNoelDifficulty(
          const NoelDifficultyState(streak: 1, level: 0), 0);
      expect(r.state.streak, 0);
      expect(r.state.level, 0);
    });
  });

  group('xu Noel', () {
    test('mỗi 5 câu đúng = 1 xu', () {
      expect(noelCoinsForCorrect(0), 0);
      expect(noelCoinsForCorrect(4), 0);
      expect(noelCoinsForCorrect(5), 1);
      expect(noelCoinsForCorrect(9), 1);
      expect(noelCoinsForCorrect(10), 2);
      expect(noelCoinsForCorrect(23), 4);
      expect(noelCoinsForCorrect(-3), 0);
    });

    test('trần ngày 50 xu, khóa theo từng xu', () {
      expect(noelMaxCoinsPerDay, 50);
      expect(noelCoinsRemaining(0), 50);
      expect(noelCoinsRemaining(48), 2);
      expect(noelCoinsRemaining(50), 0);
      expect(noelCoinsRemaining(60), 0);
      expect(noelRewardKey('2026-12-25', 3), 'noel:2026-12-25:3');
      expect(noelDayPrefix('2026-12-25'), 'noel:2026-12-25:');
    });
  });

  group('season', () {
    const cfg = SeasonConfig(
      enabled: true,
      id: 'noel-2026',
      name: 'Châu rơi Noel',
      startDate: '2026-12-05',
      endDate: '2026-12-26',
    );

    test('mở trong khoảng ngày, đóng ngoài khoảng', () {
      expect(seasonIsOpen(cfg, '2026-12-05'), isTrue);
      expect(seasonIsOpen(cfg, '2026-12-25'), isTrue);
      expect(seasonIsOpen(cfg, '2026-12-26'), isTrue);
      expect(seasonIsOpen(cfg, '2026-12-04'), isFalse);
      expect(seasonIsOpen(cfg, '2026-12-27'), isFalse);
    });

    test('tắt hoặc thiếu cấu hình → đóng', () {
      expect(seasonIsOpen(null, '2026-12-25'), isFalse);
      const off = SeasonConfig(
        enabled: false,
        id: 'noel-2026',
        name: 'Châu rơi Noel',
        startDate: '2026-12-05',
        endDate: '2026-12-26',
      );
      expect(seasonIsOpen(off, '2026-12-25'), isFalse);
    });

    test('ngày sai định dạng → đóng (an toàn)', () {
      const bad = SeasonConfig(
        enabled: true,
        id: 'x',
        name: 'x',
        startDate: '05/12/2026',
        endDate: '2026-12-26',
      );
      expect(seasonIsOpen(bad, '2026-12-25'), isFalse);
      expect(seasonIsOpen(cfg, '25-12-2026'), isFalse);
    });

    test('parseSeasonConfig đọc đúng JSON của Soạn bài', () {
      final parsed = parseSeasonConfig({
        'enabled': true,
        'id': 'noel-2026',
        'name': 'Châu rơi Noel',
        'start_date': '2026-12-05',
        'end_date': '2026-12-26',
      });
      expect(parsed, isNotNull);
      expect(parsed!.enabled, isTrue);
      expect(parsed.id, 'noel-2026');
      expect(parsed.startDate, '2026-12-05');
      expect(parsed.endDate, '2026-12-26');
      expect(parseSeasonConfig('không phải map'), isNull);
      expect(parseSeasonConfig(null), isNull);
      // enabled dạng số 1 (SQLite) cũng đọc được.
      expect(parseSeasonConfig({'enabled': 1})!.enabled, isTrue);
      expect(parseSeasonConfig({'enabled': 0})!.enabled, isFalse);
    });
  });
}
