import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/models/question.dart';
import 'package:toan_lop_5/services/practice_flow_logic.dart';

Question _q(String id, int difficulty) => Question(
      id: id,
      lessonId: 'lesson1',
      type: QuestionType.mcq,
      difficulty: difficulty,
      prompt: 'Câu $id',
      options: const ['1', '2', '3', '4'],
      answerRaw: '1',
    );

void main() {
  group('comboMilestoneReached', () {
    test('chỉ kích hoạt đúng tại mốc 3/5/8', () {
      expect(comboMilestoneReached(3), 3);
      expect(comboMilestoneReached(5), 5);
      expect(comboMilestoneReached(8), 8);
      expect(comboMilestoneReached(0), isNull);
      expect(comboMilestoneReached(2), isNull);
      expect(comboMilestoneReached(4), isNull);
      expect(comboMilestoneReached(6), isNull);
      expect(comboMilestoneReached(9), isNull);
    });
  });

  group('comboChestCoins / comboChestKey', () {
    test('xu rương trong khoảng 3–5', () {
      for (var seed = 0; seed < 100; seed++) {
        final coins = comboChestCoins(Random(seed));
        expect(coins, inInclusiveRange(3, 5), reason: 'seed $seed');
      }
    });

    test('khóa duy nhất theo lượt', () {
      expect(comboChestKey('abc'), 'combochest:abc');
      expect(comboChestKey('x1'), isNot(comboChestKey('x2')));
    });

    test('khóa theo ngày + tiền tố đếm trong ngày', () {
      expect(comboChestKeyForDay('abc', '2026-12-04'),
          'combochest:2026-12-04:abc');
      expect(comboChestDayPrefix('2026-12-04'), 'combochest:2026-12-04:');
      // Khóa theo ngày phải bắt đầu bằng tiền tố đếm của chính ngày đó.
      expect(
          comboChestKeyForDay('abc', '2026-12-04')
              .startsWith(comboChestDayPrefix('2026-12-04')),
          isTrue);
      // Khóa ngày khác / khóa cũ không ngày không bị đếm nhầm.
      expect(
          comboChestKeyForDay('abc', '2026-12-03')
              .startsWith(comboChestDayPrefix('2026-12-04')),
          isFalse);
      expect(comboChestKey('abc').startsWith(comboChestDayPrefix('2026-12-04')),
          isFalse);
    });

    test('trần 3 rương có xu mỗi ngày', () {
      expect(maxComboChestsPerDay, 3);
      expect(canClaimComboChest(0), isTrue);
      expect(canClaimComboChest(2), isTrue);
      expect(canClaimComboChest(3), isFalse);
      expect(canClaimComboChest(5), isFalse);
    });
  });

  group('sessionProgress (endowed)', () {
    test('bắt đầu ở 15%, câu cuối 100%', () {
      expect(sessionProgress(0, 10), closeTo(0.15, 1e-9));
      expect(sessionProgress(5, 10), closeTo(0.575, 1e-9));
      expect(sessionProgress(10, 10), closeTo(1.0, 1e-9));
    });

    test('kẹp done trong [0, total] và total lạ', () {
      expect(sessionProgress(-3, 10), closeTo(0.15, 1e-9));
      expect(sessionProgress(99, 10), closeTo(1.0, 1e-9));
      expect(sessionProgress(0, 0), 1.0);
    });
  });

  group('isNearFinish', () {
    test('2 câu cuối của lượt', () {
      expect(isNearFinish(7, 10), isFalse);
      expect(isNearFinish(8, 10), isTrue);
      expect(isNearFinish(9, 10), isTrue);
      expect(isNearFinish(10, 10), isTrue);
      expect(isNearFinish(0, 0), isFalse);
    });
  });

  group('arrangePracticeOrder', () {
    test('2 câu đầu dễ nhất, giữa khó dần, cuối vừa sức', () {
      // 10 câu: 4 mức 1, 4 mức 2, 2 mức 3 (xáo trộn sẵn).
      final picked = [
        _q('a', 2), _q('b', 3), _q('c', 1), _q('d', 2), _q('e', 1),
        _q('f', 3), _q('g', 1), _q('h', 2), _q('i', 1), _q('j', 2),
      ];
      final out = arrangePracticeOrder(picked);
      expect(out.length, 10);
      expect(out.map((q) => q.id).toSet().length, 10);
      // 2 câu đầu là mức 1.
      expect(out[0].difficulty, 1);
      expect(out[1].difficulty, 1);
      // Phần giữa (vị trí 2..8) difficulty không giảm.
      for (var i = 3; i <= 8; i++) {
        expect(out[i].difficulty, greaterThanOrEqualTo(out[i - 1].difficulty),
            reason: 'vị trí $i');
      }
      // Câu cuối vừa sức: trung vị difficulty = 2.
      expect(out.last.difficulty, 2);
    });

    test('cùng độ khó: ưu tiên câu đã từng đúng cho 2 câu đầu', () {
      final picked = [
        _q('sai', 1), _q('chua', 1), _q('dung', 1), _q('x', 2),
        _q('y', 2), _q('z', 2), _q('w', 3),
      ];
      final out = arrangePracticeOrder(
        picked,
        answeredIds: {'sai', 'dung', 'x'},
        wrongIds: {'sai'},
      );
      expect(out[0].id, 'dung');
      expect(out[1].id, 'chua');
    });

    test('lượt ngắn ≤ 3 câu giữ nguyên thứ tự', () {
      final picked = [_q('a', 3), _q('b', 1), _q('c', 2)];
      final out = arrangePracticeOrder(picked);
      expect(out.map((q) => q.id).toList(), ['a', 'b', 'c']);
    });

    test('không đổi tập câu đã chọn', () {
      final picked = [
        _q('a', 1), _q('b', 1), _q('c', 2), _q('d', 2),
        _q('e', 2), _q('f', 3), _q('g', 3), _q('h', 3),
      ];
      final out = arrangePracticeOrder(picked);
      expect(out.map((q) => q.id).toSet(),
          picked.map((q) => q.id).toSet());
    });
  });
}
