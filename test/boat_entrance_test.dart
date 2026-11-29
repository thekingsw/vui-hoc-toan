import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/shop/boat_entrance.dart';

void main() {
  group('boatEntrance', () {
    test('điểm mốc: u=0 hiện rõ, u=split mờ hẳn, u=1 hiện rõ ở vị trí nghỉ', () {
      expect(boatEntrance(0, 400).opacity, closeTo(1, 1e-9));
      expect(boatEntrance(boatEntranceSplit, 400).opacity, closeTo(0, 1e-9));
      final end = boatEntrance(1, 400);
      expect(end.opacity, closeTo(1, 1e-9));
      expect(end.dx, closeTo(0, 1e-9));
    });

    test('khi còn nhìn thấy, thuyền không bao giờ đi sang phải', () {
      for (var i = 0; i < 100; i++) {
        final a = boatEntrance(i / 100, 400);
        final b = boatEntrance((i + 1) / 100, 400);
        if (a.opacity > 0.02 && b.opacity > 0.02) {
          expect(b.dx, lessThanOrEqualTo(a.dx + 1e-9),
              reason: 'u=${i / 100} → ${(i + 1) / 100}');
        }
      }
    });
  });
}
