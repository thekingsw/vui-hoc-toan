import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/minigame/reindeer_logic.dart';

void main() {
  group('reindeerNextDelaySeconds', () {
    test('luôn trong khoảng 25–35 giây', () {
      final rng = math.Random(42);
      for (var i = 0; i < 500; i++) {
        final d = reindeerNextDelaySeconds(rng);
        expect(d, greaterThanOrEqualTo(reindeerMinDelaySeconds));
        expect(d, lessThanOrEqualTo(reindeerMaxDelaySeconds));
      }
    });

    test('có biến thiên (không cố định một giá trị)', () {
      final rng = math.Random(7);
      final values = {for (var i = 0; i < 100; i++) reindeerNextDelaySeconds(rng)};
      expect(values.length, greaterThan(5));
    });
  });

  group('reindeerFliesRight', () {
    test('xen kẽ hướng theo lượt bay', () {
      expect(reindeerFliesRight(0), isTrue);
      expect(reindeerFliesRight(1), isFalse);
      expect(reindeerFliesRight(2), isTrue);
      expect(reindeerFliesRight(3), isFalse);
    });
  });

  group('reindeerXFraction', () {
    test('bay sang phải: từ ngoài mép trái tới ngoài mép phải', () {
      expect(reindeerXFraction(0, fliesRight: true), closeTo(-0.2, 1e-9));
      expect(reindeerXFraction(0.5, fliesRight: true), closeTo(0.5, 1e-9));
      expect(reindeerXFraction(1, fliesRight: true), closeTo(1.2, 1e-9));
    });

    test('bay sang trái: ngược lại', () {
      expect(reindeerXFraction(0, fliesRight: false), closeTo(1.2, 1e-9));
      expect(reindeerXFraction(0.5, fliesRight: false), closeTo(0.5, 1e-9));
      expect(reindeerXFraction(1, fliesRight: false), closeTo(-0.2, 1e-9));
    });

    test('kẹp tiến trình ngoài 0..1', () {
      expect(reindeerXFraction(-1, fliesRight: true), closeTo(-0.2, 1e-9));
      expect(reindeerXFraction(2, fliesRight: true), closeTo(1.2, 1e-9));
    });
  });

  group('reindeerTrailOpacity', () {
    test('ngay sau xe rõ nhất, mờ dần về 0', () {
      expect(reindeerTrailOpacity(0), closeTo(0.8, 1e-9));
      expect(reindeerTrailOpacity(0.125), closeTo(0.4, 1e-9));
      expect(reindeerTrailOpacity(0.25), 0);
      expect(reindeerTrailOpacity(0.5), 0);
    });
  });
}
