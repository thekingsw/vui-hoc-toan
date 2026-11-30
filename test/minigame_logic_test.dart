import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/minigame_logic.dart';

void main() {
  group('makeNumberSet', () {
    for (final difficulty in [1, 2]) {
      test('độ khó $difficulty: đủ tính chất qua 200 seed', () {
        for (var seed = 0; seed < 200; seed++) {
          final rng = Random(seed * 31 + difficulty);
          final set = makeNumberSet(difficulty, rng);
          // 4..6 số.
          expect(set.length, inInclusiveRange(4, 6), reason: 'seed $seed');
          // Giá trị khác nhau (thứ tự đúng duy nhất).
          final values = set.map((s) => s.replaceAll(',', '.')).toSet();
          expect(values.length, set.length, reason: 'seed $seed: $set');
          final calcValues = set.toSet();
          expect(calcValues.length, set.length);
          // Ít nhất hai số cùng phần nguyên.
          final intParts = set.map(intPartOf).toList();
          final hasSameIntPart =
              intParts.toSet().length < intParts.length;
          expect(hasSameIntPart, isTrue, reason: 'seed $seed: $set');
          // Ít nhất một cặp khác độ dài phần thập phân.
          final places = set.map(decimalPlacesOf).toSet();
          expect(places.length, greaterThan(1), reason: 'seed $seed: $set');
          // Giới hạn chữ số thập phân theo độ khó.
          for (final s in set) {
            if (difficulty == 1) {
              expect(decimalPlacesOf(s), lessThanOrEqualTo(1),
                  reason: 'seed $seed: $s');
            } else {
              expect(decimalPlacesOf(s), lessThanOrEqualTo(3),
                  reason: 'seed $seed: $s');
              expect(decimalPlacesOf(s), greaterThanOrEqualTo(1),
                  reason: 'seed $seed: $s');
            }
          }
          // Thứ tự sắp xếp duy nhất: sắp tăng dần thì nghiêm ngặt tăng.
          final order = sortedOrder(set, ascending: true);
          for (var i = 1; i < order.length; i++) {
            expect(
                compareDecimals(set[order[i - 1]], set[order[i]]), lessThan(0),
                reason: 'seed $seed: $set');
          }
        }
      });
    }

    test('count chỉ định được tôn trọng', () {
      for (var n = 4; n <= 6; n++) {
        final set = makeNumberSet(2, Random(7), count: n);
        expect(set.length, n);
      }
    });
  });

  group('sortedOrder + compareDecimals', () {
    test('bộ số ví dụ DESIGN F6.6', () {
      const set = ['3,45', '3,5', '3,405', '3,054'];
      final asc = sortedOrder(set, ascending: true).map((i) => set[i]);
      expect(asc, ['3,054', '3,405', '3,45', '3,5']);
      final desc = sortedOrder(set, ascending: false).map((i) => set[i]);
      expect(desc, ['3,5', '3,45', '3,405', '3,054']);
    });

    test('so sánh chính xác không dùng double', () {
      expect(compareDecimals('3,45', '3,5'), lessThan(0));
      expect(compareDecimals('0,1', '0,10'), 0);
      expect(compareDecimals('10,25', '9,9'), greaterThan(0));
      expect(compareDecimals('5', '4,999'), greaterThan(0));
    });
  });

  group('decimalPlacesOf / intPartOf / isLengthConfusion', () {
    test('đếm chữ số thập phân', () {
      expect(decimalPlacesOf('3'), 0);
      expect(decimalPlacesOf('3,5'), 1);
      expect(decimalPlacesOf('3,405'), 3);
      expect(intPartOf('12,5'), 12);
    });

    test('nhầm vì độ dài: cùng phần nguyên, khác độ dài', () {
      expect(isLengthConfusion('3,45', '3,5'), isTrue);
      expect(isLengthConfusion('3,5', '3,45'), isTrue);
      expect(isLengthConfusion('4,5', '3,45'), isFalse);
      expect(isLengthConfusion('3,45', '3,46'), isFalse);
    });
  });

  group('thưởng xu mini game', () {
    test('khóa mini:\$date:\$n và trần 3 lượt/ngày', () {
      expect(miniRewardKey('2026-11-30', 1), 'mini:2026-11-30:1');
      expect(miniDayPrefix('2026-11-30'), 'mini:2026-11-30:');
      expect(canClaimMiniCoin(0), isTrue);
      expect(canClaimMiniCoin(2), isTrue);
      expect(canClaimMiniCoin(3), isFalse);
      expect(canClaimMiniCoin(4), isFalse);
      expect(miniCoinReward, 5);
    });
  });

  group('miniPraiseFor', () {
    test('theo tỉ lệ đúng (DESIGN F6.5)', () {
      expect(miniPraiseFor(0.8), 'Siêu quá!');
      expect(miniPraiseFor(1.0), 'Siêu quá!');
      expect(miniPraiseFor(0.79), 'Khá lắm, con tiến bộ rồi!');
      expect(miniPraiseFor(0.5), 'Khá lắm, con tiến bộ rồi!');
      expect(miniPraiseFor(0.49), 'Không sao, lần sau mình thử tiếp nhé!');
      expect(miniPraiseFor(0), 'Không sao, lần sau mình thử tiếp nhé!');
    });
  });
}
