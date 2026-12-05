import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/shop/rewards.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';

void main() {
  group('xu theo sao Thử thách', () {
    test('tích lũy 30/60/100', () {
      expect(cumulativeStarCoins(0), 0);
      expect(cumulativeStarCoins(1), 30);
      expect(cumulativeStarCoins(2), 60);
      expect(cumulativeStarCoins(3), 100);
    });

    test('chỉ trả phần chênh khi lên mức', () {
      expect(starCoinReward(1, 0), 30);
      expect(starCoinReward(2, 1), 30);
      expect(starCoinReward(3, 2), 40);
      expect(starCoinReward(3, 0), 100);
      expect(starCoinReward(1, 2), 0);
      expect(starCoinReward(0, 0), 0);
    });

    test('khóa nhận theo từng mức, tổng bằng phần chênh', () {
      final claims = bossStarClaims('dao1', 3);
      expect(claims.map((c) => c.$1),
          ['boss:dao1:star1', 'boss:dao1:star2', 'boss:dao1:star3']);
      expect(claims.fold(0, (sum, c) => sum + c.$2), 100);
      expect(bossStarClaims('dao1', 0), isEmpty);
    });
  });

  group('khóa thưởng', () {
    test('đúng định dạng SPEC', () {
      expect(questionRewardKey('q1'), 'q:q1');
      expect(practiceRewardKey('bai1', 2), 'practice:bai1:2');
    });
  });

  group('shop items', () {
    test('parse + nhóm cùng slot', () {
      final items = parseShopItems({
        'items': [
          {
            'id': 'hat_a',
            'name': 'Mũ A',
            'slot': 'hat',
            'price': 40,
            'asset': 'a.webp',
            'anchor': {'x': 0.5, 'y': 0.1, 'scale': 0.5},
          },
          {
            'id': 'hat_b',
            'name': 'Mũ B',
            'slot': 'hat',
            'price': 60,
            'asset': 'b.webp',
            'anchor': {'x': 0.5, 'y': 0.1, 'scale': 0.5},
          },
          {
            'id': 'boat_a',
            'name': 'Thuyền',
            'slot': 'boat',
            'price': 250,
            'asset': 'c.webp',
          },
        ],
      });
      expect(items.length, 3);
      expect(items.first.isMascotItem, isTrue);
      expect(items.last.isMascotItem, isFalse);
      expect(slotItemIds(items, items.first), ['hat_a', 'hat_b']);
    });
  });

  group('xu Luyện tập theo ngày (chống farm)', () {
    test('khóa theo ngày + tiền tố đếm', () {
      expect(practiceRewardKeyForDay('bai1', '2026-11-28', 0),
          'practice:bai1:2026-11-28:0');
      expect(practiceDayPrefix('bai1', '2026-11-28'),
          'practice:bai1:2026-11-28:');
    });

    test('đúng ≥ 6/10 mới được xu', () {
      expect(
          canClaimPracticeCoin(correct: 6, total: 10, claimedToday: 0),
          isTrue);
      expect(
          canClaimPracticeCoin(correct: 5, total: 10, claimedToday: 0),
          isFalse);
      expect(
          canClaimPracticeCoin(correct: 10, total: 10, claimedToday: 0),
          isTrue);
    });

    test('tối đa 3 lượt có xu mỗi ngày', () {
      expect(
          canClaimPracticeCoin(correct: 10, total: 10, claimedToday: 2),
          isTrue);
      expect(
          canClaimPracticeCoin(correct: 10, total: 10, claimedToday: 3),
          isFalse);
    });

    test('tổng 0 câu thì không', () {
      expect(
          canClaimPracticeCoin(correct: 0, total: 0, claimedToday: 0),
          isFalse);
    });

    test('mẫu LIKE đếm tổng mọi bài trong ngày', () {
      expect(practiceDayPattern('2026-12-04'), 'practice:%:2026-12-04:%');
    });

    test('trần toàn cục 6 lượt có xu mỗi ngày (mọi bài)', () {
      expect(maxPracticeCoinsPerDayTotal, 6);
      // Bài này chưa nhận lượt nào nhưng tổng mọi bài đã chạm trần.
      expect(
          canClaimPracticeCoin(
              correct: 10, total: 10, claimedToday: 0, claimedTotalToday: 5),
          isTrue);
      expect(
          canClaimPracticeCoin(
              correct: 10, total: 10, claimedToday: 0, claimedTotalToday: 6),
          isFalse);
      expect(
          canClaimPracticeCoin(
              correct: 10, total: 10, claimedToday: 1, claimedTotalToday: 9),
          isFalse);
    });

    test('trần theo bài vẫn áp độc lập với trần toàn cục', () {
      expect(
          canClaimPracticeCoin(
              correct: 10, total: 10, claimedToday: 3, claimedTotalToday: 3),
          isFalse);
      expect(
          canClaimPracticeCoin(
              correct: 10, total: 10, claimedToday: 2, claimedTotalToday: 5),
          isTrue);
    });
  });
}
