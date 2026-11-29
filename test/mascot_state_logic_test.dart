import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/mascot/mascot_controller.dart';
import 'package:toan_lop_5/game/mascot/mascot_state_logic.dart';
import 'package:toan_lop_5/providers/app_providers.dart';

void main() {
  group('spriteAt', () {
    test('browse: think 0,9 s rồi neutral', () {
      expect(spriteAt(MascotState.browse, 0.5), MascotMood.think);
      expect(spriteAt(MascotState.browse, 1.0), MascotMood.neutral);
    });

    test('tryOn: thay đồ neutral, rồi happy 1 s, rồi neutral', () {
      expect(spriteAt(MascotState.tryOn, 0.3), MascotMood.neutral);
      expect(spriteAt(MascotState.tryOn, 1.0), MascotMood.happy);
      expect(spriteAt(MascotState.tryOn, 1.7), MascotMood.neutral);
    });

    test('cantAfford: sad 1,2 s → think 1 s → neutral', () {
      expect(spriteAt(MascotState.cantAfford, 0.5), MascotMood.sad);
      expect(spriteAt(MascotState.cantAfford, 1.5), MascotMood.think);
      expect(spriteAt(MascotState.cantAfford, 2.3), MascotMood.neutral);
    });

    test('comfort: sad 0,8 s → think 1,2 s → neutral', () {
      expect(spriteAt(MascotState.comfort, 0.4), MascotMood.sad);
      expect(spriteAt(MascotState.comfort, 1.2), MascotMood.think);
      expect(spriteAt(MascotState.comfort, 2.1), MascotMood.neutral);
    });

    test('cool: neutral tới 70% rồi happy', () {
      expect(spriteAt(MascotState.cool, 0.5), MascotMood.neutral);
      expect(spriteAt(MascotState.cool, 1.3), MascotMood.happy);
    });

    test('dance: lật sổ happy/neutral mỗi 0,18 s', () {
      expect(spriteAt(MascotState.dance, 0), MascotMood.happy);
      expect(spriteAt(MascotState.dance, 0.2), MascotMood.neutral);
      expect(spriteAt(MascotState.dance, 0.4), MascotMood.happy);
      expect(spriteAt(MascotState.dance, 0.6), MascotMood.neutral);
    });

    test('cheer/spin luôn happy, idle luôn neutral', () {
      expect(spriteAt(MascotState.cheer, 0.7), MascotMood.happy);
      expect(spriteAt(MascotState.spin, 0.5), MascotMood.happy);
      expect(spriteAt(MascotState.idle, 3), MascotMood.neutral);
    });
  });

  group('motionAt', () {
    test('cantAfford lắc đầu trong 0,4 s đầu', () {
      final p = motionAt(MascotState.cantAfford, 0.1);
      expect(p.rot.abs(), greaterThan(0));
      expect(p.rot.abs(), lessThanOrEqualTo(4));
    });

    test('dance: không trượt ngang (dx = 0), rot theo sin chu kỳ 0,72, dy không dương', () {
      final p = motionAt(MascotState.dance, 0.18);
      expect(p.dx, closeTo(0, 1e-9));
      expect(p.dy, lessThanOrEqualTo(0));
      expect(p.rot, greaterThan(0));
    });

    test('tryOn sau 0,6 s nhảy nhỏ (dy âm)', () {
      expect(motionAt(MascotState.tryOn, 1.1).dy, lessThan(0));
    });

    test('mọi trạng thái: không dịch ngang quá 0,03 cỡ linh vật', () {
      for (final s in MascotState.values) {
        final dur = stateDuration(s);
        final limit = dur.isInfinite ? 10.0 : dur;
        for (var t = 0.0; t <= limit; t += 0.05) {
          expect(motionAt(s, t).dx.abs(), lessThanOrEqualTo(0.03),
              reason: '$s tại t=$t');
        }
      }
    });
  });

  group('phản ứng sự kiện game (F9 mục 3.3)', () {
    test('happyHop: happy + nhảy nhẹ 0,6 s', () {
      expect(spriteAt(MascotState.happyHop, 0.3), MascotMood.happy);
      expect(motionAt(MascotState.happyHop, 0.3).dy, lessThan(0));
      expect(stateDuration(MascotState.happyHop), 0.6);
    });

    test('thinkHold: think 1,0 s', () {
      expect(spriteAt(MascotState.thinkHold, 0.5), MascotMood.think);
      expect(stateDuration(MascotState.thinkHold), 1.0);
    });
  });

  group('tật nhỏ', () {
    test('dáng và thời lượng từng tật', () {
      expect(trickSprite(IdleTrick.lookAround), MascotMood.think);
      expect(trickSprite(IdleTrick.smile), MascotMood.happy);
      expect(trickDuration(IdleTrick.lookAround), 1.3);
      expect(trickDuration(IdleTrick.smile), 0.9);
      expect(trickDuration(IdleTrick.stretch), 0.8);
    });

    test('stretch giãn sy tối đa 1,06', () {
      expect(trickMotion(IdleTrick.stretch, 0.4).sy, closeTo(1.06, 0.001));
    });
  });

  test('stateDuration: idle vô hạn, các trạng thái hữu hạn', () {
    expect(stateDuration(MascotState.idle), double.infinity);
    expect(stateDuration(MascotState.dance), 1.8);
    expect(stateDuration(MascotState.cantAfford), 2.2);
    expect(stateDuration(MascotState.comfort), 2.0);
  });
}
