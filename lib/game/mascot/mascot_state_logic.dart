import 'dart:math' as math;

import '../../providers/app_providers.dart';
import 'emote_logic.dart';
import 'mascot_controller.dart';

/// Máy trạng thái linh vật (F9 mục 3.1–3.2): hàm thuần cho dáng
/// ảnh và chuyển động theo trạng thái + thời gian. Widget chỉ việc
/// chạy đồng hồ và vẽ theo hai hàm này.

/// Thời lượng (giây) của từng trạng thái; idle lặp vô hạn.
double stateDuration(MascotState s) => switch (s) {
      MascotState.idle => double.infinity,
      MascotState.browse => 1.4,
      MascotState.tryOn => 1.6,
      MascotState.bought => 1.4,
      MascotState.cantAfford => 2.2,
      MascotState.cheer => emoteDuration[Emote.cheer]!,
      MascotState.cool => emoteDuration[Emote.cool]!,
      MascotState.spin => emoteDuration[Emote.spin]!,
      MascotState.dance => 1.8,
      MascotState.comfort => 2.0,
      MascotState.happyHop => 0.6,
      MascotState.thinkHold => 1.0,
    };

/// Dáng ảnh tại thời điểm [t] giây của trạng thái [s].
MascotMood spriteAt(MascotState s, double t) => switch (s) {
      MascotState.idle => MascotMood.neutral,
      MascotState.browse => t < 0.9 ? MascotMood.think : MascotMood.neutral,
      MascotState.tryOn => t < 0.6
          ? MascotMood.neutral
          : (t < 1.6 ? MascotMood.happy : MascotMood.neutral),
      MascotState.bought => t < 0.6 ? MascotMood.neutral : MascotMood.happy,
      MascotState.cantAfford => t < 1.2
          ? MascotMood.sad
          : (t < 2.2 ? MascotMood.think : MascotMood.neutral),
      MascotState.cheer => MascotMood.happy,
      MascotState.cool =>
        t < 0.7 * stateDuration(MascotState.cool)
            ? MascotMood.neutral
            : MascotMood.happy,
      MascotState.spin => MascotMood.happy,
      // Lật sổ: happy ↔ neutral mỗi 0,18 s, bắt đầu bằng happy.
      MascotState.dance =>
        (t / 0.18).floor().isEven ? MascotMood.happy : MascotMood.neutral,
      MascotState.comfort => t < 0.8
          ? MascotMood.sad
          : (t < 2.0 ? MascotMood.think : MascotMood.neutral),
      MascotState.happyHop => MascotMood.happy,
      MascotState.thinkHold => MascotMood.think,
    };

/// Chuyển động tại thời điểm [t] giây của trạng thái [s].
MascotPose motionAt(MascotState s, double t) {
  switch (s) {
    case MascotState.idle:
      return idlePose(t);
    case MascotState.browse:
      return idlePose(t);
    case MascotState.tryOn:
      // 0–0,6 s là chuỗi thay đồ (widget lo); sau đó nhảy nhỏ.
      if (t < 0.6) return const MascotPose();
      final v = (t - 0.6).clamp(0.0, 1.0);
      return MascotPose(dy: -0.06 * math.sin(v * math.pi));
    case MascotState.bought:
      return const MascotPose();
    case MascotState.cantAfford:
      // Lắc đầu ±4° × 3 trong 0,4 s đầu của đoạn sad.
      if (t < 0.4) {
        return MascotPose(rot: 4 * math.sin(2 * math.pi * 3 * t / 0.4));
      }
      return idlePose(t);
    case MascotState.cheer:
      return emotePose(Emote.cheer, _u(s, t));
    case MascotState.cool:
      return emotePose(Emote.cool, _u(s, t));
    case MascotState.spin:
      return emotePose(Emote.spin, _u(s, t));
    case MascotState.dance:
      return MascotPose(
        dx: 0.03 * math.sin(2 * math.pi * t / 0.72),
        dy: -0.02 * math.sin(2 * math.pi * t / 0.36).abs(),
        rot: 6 * math.sin(2 * math.pi * t / 0.72),
      );
    case MascotState.comfort:
      return idlePose(t);
    case MascotState.happyHop:
      return MascotPose(dy: -0.06 * math.sin(math.pi * (t / 0.6).clamp(0.0, 1.0)));
    case MascotState.thinkHold:
      return idlePose(t);
  }
}

double _u(MascotState s, double t) =>
    (t / stateDuration(s)).clamp(0.0, 1.0);

/// «Tật nhỏ» khi nghỉ (F9 mục 3.2 idle): widget chọn ngẫu nhiên
/// mỗi 6–9 s, không lặp lại cùng kiểu.
enum IdleTrick { lookAround, smile, stretch }

double trickDuration(IdleTrick t) => switch (t) {
      IdleTrick.lookAround => 1.3,
      IdleTrick.smile => 0.9,
      IdleTrick.stretch => 0.8,
    };

MascotMood trickSprite(IdleTrick t) => switch (t) {
      IdleTrick.lookAround => MascotMood.think,
      IdleTrick.smile => MascotMood.happy,
      IdleTrick.stretch => MascotMood.neutral,
    };

MascotPose trickMotion(IdleTrick t, double time) => switch (t) {
      IdleTrick.lookAround => const MascotPose(rot: -3),
      IdleTrick.smile =>
        MascotPose(dy: -0.04 * math.sin(math.pi * (time / 0.9).clamp(0.0, 1.0))),
      IdleTrick.stretch =>
        MascotPose(sy: 1 + 0.06 * math.sin(math.pi * (time / 0.8).clamp(0.0, 1.0))),
    };
