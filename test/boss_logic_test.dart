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
}
