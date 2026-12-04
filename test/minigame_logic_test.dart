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

  group('makeNaturalNumberSet (lớp 3)', () {
    const ranges = {1: (10, 1000), 2: (100, 10000), 3: (1000, 100000)};
    for (final difficulty in [1, 2, 3]) {
      test('độ khó $difficulty: đủ tính chất qua 200 seed', () {
        final (minValue, maxValue) = ranges[difficulty]!;
        for (var seed = 0; seed < 200; seed++) {
          final rng = Random(seed * 31 + difficulty);
          final set = makeNaturalNumberSet(difficulty, rng);
          expect(set.length, inInclusiveRange(4, 6), reason: 'seed $seed');
          // Số tự nhiên thuần: không dấu phẩy, parse được.
          final nums = set.map(int.parse).toList();
          for (final s in set) {
            expect(s.contains(','), isFalse, reason: 'seed $seed: $s');
          }
          // Giá trị khác nhau + trong phạm vi theo độ khó.
          expect(nums.toSet().length, set.length, reason: 'seed $seed: $set');
          for (final v in nums) {
            expect(v, inInclusiveRange(minValue, maxValue),
                reason: 'seed $seed: $set');
          }
          // Ít nhất một cặp gần nhau: cùng số chữ số, hiệu nhỏ hơn
          // 10^(số chữ số - 1) (chỉ khác ở hàng thấp).
          var hasClosePair = false;
          for (var i = 0; i < nums.length && !hasClosePair; i++) {
            for (var j = i + 1; j < nums.length; j++) {
              final a = nums[i], b = nums[j];
              if ('$a'.length == '$b'.length) {
                var limit = 1;
                for (var e = 0; e < '$a'.length - 1; e++) {
                  limit *= 10;
                }
                if ((a - b).abs() < limit) hasClosePair = true;
              }
            }
          }
          expect(hasClosePair, isTrue, reason: 'seed $seed: $set');
          // Thứ tự sắp xếp duy nhất, nghiêm ngặt tăng.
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
        final set = makeNaturalNumberSet(2, Random(7), count: n);
        expect(set.length, n);
      }
    });
  });

  group('makeFishingNumberSet theo lớp', () {
    test('lớp 3: mọi vòng đều là số tự nhiên', () {
      for (var round = 0; round < 5; round++) {
        for (var seed = 0; seed < 20; seed++) {
          final set = makeFishingNumberSet(
              grade: 3, round: round, rng: Random(seed), count: 5);
          for (final s in set) {
            expect(s.contains(','), isFalse,
                reason: 'round $round seed $seed: $s');
            expect(int.tryParse(s), isNotNull);
          }
        }
      }
    });

    test('lớp 3: phạm vi tăng theo vòng (vòng 4 tới 100 000)', () {
      var sawOver10000 = false;
      for (var seed = 0; seed < 50; seed++) {
        final set = makeFishingNumberSet(
            grade: 3, round: 4, rng: Random(seed), count: 6);
        for (final s in set) {
          final v = int.parse(s);
          expect(v, inInclusiveRange(1000, 100000));
          if (v > 10000) sawOver10000 = true;
        }
      }
      expect(sawOver10000, isTrue);
      // Vòng đầu chỉ tới 1 000.
      for (var seed = 0; seed < 50; seed++) {
        final set = makeFishingNumberSet(
            grade: 3, round: 0, rng: Random(seed), count: 6);
        for (final s in set) {
          expect(int.parse(s), lessThanOrEqualTo(1000));
        }
      }
    });

    test('lớp 5 và lớp khác: số thập phân như cũ', () {
      for (final grade in [5, 4, 1]) {
        expect(fishingUsesDecimals(grade), isTrue);
        var sawDecimal = false;
        for (var seed = 0; seed < 20; seed++) {
          final set = makeFishingNumberSet(
              grade: grade, round: 3, rng: Random(seed), count: 5);
          if (set.any((s) => s.contains(','))) sawDecimal = true;
        }
        expect(sawDecimal, isTrue, reason: 'grade $grade');
      }
      expect(fishingUsesDecimals(3), isFalse);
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
    test('khóa mini:\$date:\$n và trần 2 lượt/ngày, 2 xu/lượt', () {
      expect(miniRewardKey('2026-11-30', 1), 'mini:2026-11-30:1');
      expect(miniDayPrefix('2026-11-30'), 'mini:2026-11-30:');
      expect(canClaimMiniCoin(0), isTrue);
      expect(canClaimMiniCoin(1), isTrue);
      expect(canClaimMiniCoin(2), isFalse);
      expect(canClaimMiniCoin(3), isFalse);
      expect(miniCoinReward, 2);
      expect(miniMaxRewardPerDay, 2);
    });

    test('chỉ có xu khi đúng ≥ 60%', () {
      expect(miniCoinEligible(6, 10), isTrue);
      expect(miniCoinEligible(5, 10), isFalse);
      expect(miniCoinEligible(3, 5), isTrue); // đúng 60%
      expect(miniCoinEligible(2, 5), isFalse);
      expect(miniCoinEligible(10, 10), isTrue);
      expect(miniCoinEligible(0, 10), isFalse);
      expect(miniCoinEligible(0, 0), isFalse);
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
