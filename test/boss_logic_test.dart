import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/boss/boss_logic.dart';
import 'package:toan_lop_5/services/scoring.dart';

void main() {
  group('hpSegmentsLeft', () {
    test('chưa trúng câu nào thì còn đủ khúc', () {
      expect(hpSegmentsLeft(0, 10), 10);
    });

    test('trúng 5 thì còn 5 khúc', () {
      expect(hpSegmentsLeft(5, 10), 5);
    });

    test('trúng đủ 10 thì hết máu', () {
      expect(hpSegmentsLeft(10, 10), 0);
    });

    test('kẹp khi số trúng vượt tổng hoặc âm', () {
      expect(hpSegmentsLeft(15, 10), 0);
      expect(hpSegmentsLeft(-2, 10), 10);
      expect(hpSegmentsLeft(3, 0), 0);
    });
  });

  group('starMarkers', () {
    test('total 10 cho mốc 6/8/9 như DESIGN F5', () {
      expect(starMarkers(10), [6, 8, 9]);
    });

    test('mốc khớp starsFor ở mọi tổng khác', () {
      for (final total in [5, 8, 12, 20]) {
        final markers = starMarkers(total);
        expect(markers.length, 3);
        for (var tier = 1; tier <= 3; tier++) {
          final m = markers[tier - 1];
          expect(starsFor(m, total: total), greaterThanOrEqualTo(tier));
          if (m > 0) {
            expect(starsFor(m - 1, total: total), lessThan(tier));
          }
        }
      }
    });

    test('total không hợp lệ trả danh sách rỗng', () {
      expect(starMarkers(0), isEmpty);
      expect(starMarkers(-1), isEmpty);
    });
  });

  group('starsReached', () {
    test('khớp starsFor', () {
      expect(starsReached(5, 10), 0);
      expect(starsReached(6, 10), 1);
      expect(starsReached(8, 10), 2);
      expect(starsReached(9, 10), 3);
      expect(starsReached(10, 10), 3);
    });
  });

  group('rương mốc máu boss', () {
    test('mốc máu còn lại total 10 là [5, 3, 0]', () {
      expect(bossRewardRemainingMarks(10), [5, 3, 0]);
      expect(bossRewardRemainingMarks(0), isEmpty);
      expect(bossRewardRemainingMarks(-1), isEmpty);
    });

    test('xu tích lũy theo máu đã đánh: 5→30, 7→60, 10→100', () {
      expect(bossRewardFor(0, 10), 0);
      expect(bossRewardFor(4, 10), 0); // còn 6 máu, chưa chạm mốc
      expect(bossRewardFor(5, 10), 30); // còn 5 máu
      expect(bossRewardFor(6, 10), 30);
      expect(bossRewardFor(7, 10), 60); // còn 3 máu
      expect(bossRewardFor(9, 10), 60);
      expect(bossRewardFor(10, 10), 100); // hạ gục
      expect(bossRewardFor(15, 10), 100); // kẹp dữ liệu lạ
      expect(bossRewardFor(5, 0), 0);
    });

    test('trạng thái đạt từng mốc', () {
      expect(bossRewardReached(0, 10), [false, false, false]);
      expect(bossRewardReached(4, 10), [false, false, false]);
      expect(bossRewardReached(5, 10), [true, false, false]);
      expect(bossRewardReached(6, 10), [true, false, false]);
      expect(bossRewardReached(7, 10), [true, true, false]);
      expect(bossRewardReached(9, 10), [true, true, false]);
      expect(bossRewardReached(10, 10), [true, true, true]);
      expect(bossRewardReached(5, 0), isEmpty);
    });

    test('xu từng mốc tích lũy 30/60/100 khớp bossRewardFor', () {
      expect(bossRewardTierCoins, [30, 60, 100]);
      // Phần chênh từng mốc: 30 + 30 + 40 = 100.
      expect(bossRewardTierCoins[0], 30);
      expect(bossRewardTierCoins[1] - bossRewardTierCoins[0], 30);
      expect(bossRewardTierCoins[2] - bossRewardTierCoins[1], 40);
    });

    test('rương đứng trên khúc phải nhất còn máu của mốc', () {
      // Mốc còn 5 → khúc 4, còn 3 → khúc 2, hạ gục → khúc 0.
      expect(bossChestSegmentIndex(5, 10), 4);
      expect(bossChestSegmentIndex(3, 10), 2);
      expect(bossChestSegmentIndex(0, 10), 0);
      expect(bossChestSegmentIndex(99, 10), 9); // kẹp trong thanh
      expect(bossChestSegmentIndex(5, 0), 0);
    });

    test('mốc theo tỉ lệ với total khác', () {
      // total 20: còn [10, 6, 0] → 10 trúng = 30, 14 = 60, 20 = 100.
      expect(bossRewardRemainingMarks(20), [10, 6, 0]);
      expect(bossRewardFor(9, 20), 0);
      expect(bossRewardFor(10, 20), 30);
      expect(bossRewardFor(14, 20), 60);
      expect(bossRewardFor(20, 20), 100);
    });
  });

  group('bossPraiseFor', () {
    test('lời linh vật theo DESIGN F5.4', () {
      expect(bossPraiseFor(6), 'Con hạ được nó rồi!');
      expect(bossPraiseFor(7), 'Con hạ được nó rồi!');
      expect(bossPraiseFor(8), 'Giỏi quá, thêm chút nữa là ba sao!');
      expect(bossPraiseFor(9), 'Hoàn hảo! Nó không thể chạm vào con!');
      expect(bossPraiseFor(10), 'Hoàn hảo! Nó không thể chạm vào con!');
      expect(bossPraiseFor(5), isNull);
    });
  });

  group('hueMatrix', () {
    test('0 độ là ma trận đơn vị', () {
      final m = hueMatrix(0);
      expect(m.length, 20);
      expect(m[0], closeTo(1, 1e-9));
      expect(m[6], closeTo(1, 1e-9));
      expect(m[12], closeTo(1, 1e-9));
      expect(m[18], 1);
      expect(m[1], closeTo(0, 1e-9));
      expect(m[5], closeTo(0, 1e-9));
    });

    test('360 độ quay về đơn vị', () {
      final m = hueMatrix(360);
      expect(m[0], closeTo(1, 1e-9));
      expect(m[6], closeTo(1, 1e-9));
      expect(m[12], closeTo(1, 1e-9));
    });

    test('40 độ khác đơn vị', () {
      final m = hueMatrix(40);
      expect(m[0], isNot(closeTo(1, 1e-6)));
    });
  });

  group('pha 2 + câu quyết định', () {
    test('pha 2 khi máu còn ≤ một nửa (total 10: từ 5 trúng)', () {
      expect(isPhase2(0, 10), isFalse);
      expect(isPhase2(4, 10), isFalse); // còn 6 khúc
      expect(isPhase2(5, 10), isTrue); // còn 5 khúc
      expect(isPhase2(9, 10), isTrue);
      expect(isPhase2(10, 10), isTrue);
    });

    test('pha 2 với total khác + dữ liệu lạ', () {
      expect(isPhase2(2, 4), isTrue); // còn 2/4
      expect(isPhase2(1, 4), isFalse); // còn 3/4
      expect(isPhase2(0, 0), isFalse);
      expect(isPhase2(3, 0), isFalse);
    });

    test('màu pha 2 cộng 140 độ', () {
      expect(phase2Hue(0), 140);
      expect(phase2Hue(40), 180);
    });

    test('câu quyết định là câu cuối', () {
      expect(isFinalQuestion(9, 10), isTrue);
      expect(isFinalQuestion(8, 10), isFalse);
      expect(isFinalQuestion(0, 1), isTrue);
      expect(isFinalQuestion(0, 0), isFalse);
    });
  });
}
