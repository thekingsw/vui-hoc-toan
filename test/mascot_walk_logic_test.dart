import 'dart:ui' show Offset, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/scene/mascot_walk_logic.dart';

void main() {
  group('walkDurationSeconds', () {
    const scene = Size(360, 780);

    test('đứng yên (khoảng cách 0) → 0,6 giây', () {
      expect(
        walkDurationSeconds(const Offset(100, 100), const Offset(100, 100),
            scene),
        closeTo(0.6, 1e-9),
      );
    });

    test('đi hết chiều cao cảnh → 1,2 giây', () {
      expect(
        walkDurationSeconds(
            const Offset(100, 0), const Offset(100, 780), scene),
        closeTo(1.2, 1e-9),
      );
    });

    test('đi nửa chiều cao → 0,9 giây', () {
      expect(
        walkDurationSeconds(
            const Offset(100, 0), const Offset(100, 390), scene),
        closeTo(0.9, 1e-9),
      );
    });

    test('khoảng cách vượt chiều cao bị kẹp ở 1,2 giây', () {
      expect(
        walkDurationSeconds(
            const Offset(0, 0), const Offset(360, 780), scene),
        closeTo(1.2, 1e-9),
      );
    });

    test('thời gian tăng dần theo khoảng cách', () {
      final near = walkDurationSeconds(
          const Offset(100, 100), const Offset(100, 200), scene);
      final far = walkDurationSeconds(
          const Offset(100, 100), const Offset(100, 600), scene);
      expect(far, greaterThan(near));
    });
  });

  group('walkSteps', () {
    test('khoảng 3 bước mỗi giây, tối thiểu 2', () {
      expect(walkSteps(0.6), 2);
      expect(walkSteps(1.2), 4);
      expect(walkSteps(0.1), 2);
    });
  });

  group('walkBobFactor', () {
    test('bằng 0 ở hai đầu, âm (nhấc lên) ở giữa bước', () {
      expect(walkBobFactor(0, 4), 0);
      expect(walkBobFactor(1, 4), 0);
      // Giữa bước đầu tiên (u = 1/(2×steps)) nhấp nhô cao nhất.
      expect(walkBobFactor(1 / 8, 4), closeTo(-0.12, 1e-9));
      // Ranh giới giữa hai bước chạm đất.
      expect(walkBobFactor(1 / 4, 4), closeTo(0, 1e-9));
    });

    test('không bao giờ dương (không chìm xuống dưới đất)', () {
      for (var i = 0; i <= 20; i++) {
        expect(walkBobFactor(i / 20, 3), lessThanOrEqualTo(0));
      }
    });
  });

  group('walkTiltRadians', () {
    test('bằng 0 ở hai đầu, lắc hai phía ở giữa', () {
      expect(walkTiltRadians(0, 4), 0);
      expect(walkTiltRadians(1, 4), 0);
      expect(walkTiltRadians(1 / 16, 4), closeTo(0.07, 1e-9));
      expect(walkTiltRadians(3 / 16, 4), closeTo(-0.07, 1e-9));
    });
  });

  group('walkFacesLeft', () {
    test('đích bên trái → lật mặt; bên phải hoặc thẳng → không', () {
      expect(walkFacesLeft(const Offset(200, 0), const Offset(100, 0)),
          isTrue);
      expect(walkFacesLeft(const Offset(100, 0), const Offset(200, 0)),
          isFalse);
      expect(walkFacesLeft(const Offset(100, 0), const Offset(100, 300)),
          isFalse);
    });
  });
}
