import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/mascot/emote_logic.dart';

void main() {
  group('idlePose', () {
    test('chu kỳ thở 2,4 giây', () {
      expect(idlePose(0).sy, closeTo(1, 1e-9));
      expect(idlePose(0.6).sy, closeTo(1.02, 1e-6));
      expect(idlePose(2.4).sy, closeTo(1, 1e-9));
      expect(idlePose(0).rot, closeTo(0, 1e-9));
    });
  });

  group('emotePose', () {
    test('cheer: đầu và cuối dy=0, sy về 1 (trừ ép chạm đất)', () {
      expect(emotePose(Emote.cheer, 0).dy, closeTo(0, 1e-9));
      expect(emotePose(Emote.cheer, 1).dy, closeTo(0, 1e-9));
      // Giữa lần nhảy: bay lên cao nhất.
      expect(emotePose(Emote.cheer, 0.25).dy, closeTo(-0.16, 1e-9));
    });

    test('spin: giữa chừng sx ≈ −1', () {
      expect(emotePose(Emote.spin, 0.5).sx, closeTo(-1, 1e-9));
      expect(emotePose(Emote.spin, 0).sx, closeTo(1, 1e-9));
      expect(emotePose(Emote.spin, 1).sx, closeTo(1, 1e-9));
    });

    test('cool: tại chỗ, dx luôn 0', () {
      for (var i = 0; i <= 100; i++) {
        expect(emotePose(Emote.cool, i / 100).dx, 0);
      }
    });

    test('không emote nào dịch ngang quá 0,03 cỡ linh vật', () {
      for (final e in Emote.values) {
        for (var i = 0; i <= 100; i++) {
          expect(emotePose(e, i / 100).dx.abs(), lessThanOrEqualTo(0.03));
        }
      }
    });

    test('mọi giá trị hữu hạn trong [0,1]', () {
      for (final e in Emote.values) {
        for (var i = 0; i <= 20; i++) {
          final p = emotePose(e, i / 20);
          expect(p.dx.isFinite && p.dy.isFinite && p.sx.isFinite &&
              p.sy.isFinite && p.rot.isFinite, isTrue);
        }
      }
    });
  });
}
