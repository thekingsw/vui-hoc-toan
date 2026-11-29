import 'dart:math' as math;

/// Hoạt hình linh vật (F8 mục 3): mọi chuyển động là phép biến đổi
/// trên một ảnh, tính từ thời gian — hàm thuần, test được.
/// dx, dy theo cỡ linh vật; rot độ. Trục co/giãn là chân linh vật.
///
/// QUY TẮC (anh chốt 29/11): chuyển động ngang lớn của cảnh cửa hàng
/// CHỈ thuộc về ShopStage._boatIn (thuyền trượt phải→trái rồi dừng
/// bên trái). Hoạt cảnh của linh vật không được dịch ngang quá 0,03
/// cỡ linh vật — có test quét trong emote_logic_test.dart và
/// mascot_state_logic_test.dart canh quy tắc này.

class MascotPose {
  const MascotPose({
    this.dx = 0,
    this.dy = 0,
    this.sx = 1,
    this.sy = 1,
    this.rot = 0,
  });

  final double dx;
  final double dy;
  final double sx;
  final double sy;
  final double rot;
}

enum Emote { cheer, cool, spin, dance }

const emoteDuration = <Emote, double>{
  Emote.cheer: 1.4,
  Emote.cool: 1.6,
  Emote.spin: 1.0,
  Emote.dance: 1.8,
};

/// Nghỉ: thở + lắc nhẹ, lặp theo t (giây).
MascotPose idlePose(double t) {
  final breath = math.sin(2 * math.pi * t / 2.4);
  return MascotPose(
    sy: 1 + 0.02 * breath,
    sx: 1 - 0.008 * breath,
    rot: 0.8 * math.sin(2 * math.pi * t / 3.6),
  );
}

/// Hoạt cảnh theo u ∈ [0, 1] (phần thời lượng đã trôi).
MascotPose emotePose(Emote e, double u) {
  final uu = u.clamp(0.0, 1.0);
  switch (e) {
    case Emote.cheer:
      // Nhảy 2 lần.
      final v = (uu * 2) % 1;
      final h = 4 * v * (1 - v);
      // Ép khi chạm đất: mạnh nhất ở đầu/cuối mỗi lần nhảy.
      final land = math.pow(1 - h, 3).toDouble();
      final sy = 1 + 0.10 * h - 0.14 * land;
      return MascotPose(
        dy: -0.16 * h,
        sy: sy,
        sx: 1 + 0.5 * (1 - sy),
        rot: 5 * math.sin(2 * math.pi * 2 * uu),
      );
    case Emote.cool:
      if (uu < 0.25) {
        final k = _easeOutCubic(uu / 0.25);
        return MascotPose(sy: 0.94 + 0.06 * k, sx: 1.03 - 0.03 * k, rot: -6 * (1 - k));
      }
      if (uu < 0.7) {
        return MascotPose(rot: -3 * math.sin((uu - 0.25) / 0.45 * math.pi));
      }
      return const MascotPose(rot: -3);
    case Emote.spin:
      final h = 4 * uu * (1 - uu);
      // Nảy ép ở cuối.
      final squash = uu > 0.85 ? 0.9 + 0.1 * (uu - 0.85) / 0.15 : 1.0;
      return MascotPose(
        sx: math.cos(2 * math.pi * uu),
        sy: squash,
        dy: -0.12 * h,
      );
    case Emote.dance:
      final t = uu * 1.8;
      return MascotPose(
        dy: -0.02 * math.sin(2 * math.pi * t / 0.36).abs(),
        rot: 6 * math.sin(2 * math.pi * t / 0.72),
      );
  }
}

double _easeOutCubic(double x) => 1 - math.pow(1 - x, 3).toDouble();
