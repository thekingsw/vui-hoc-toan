import 'package:flutter/animation.dart';

const boatEntranceSplit = 0.25;

class BoatEntrance {
  const BoatEntrance(this.dx, this.opacity);
  final double dx, opacity;
}

/// u: 0..1 (470 ms). 0–0,25: mờ dần TẠI CHỖ. 0,25–1: hiện ở bên phải
/// (+0,3·w) rồi trượt sang trái và DỪNG. Cú nhảy dx từ 0 sang +0,3·w
/// xảy ra lúc opacity = 0 nên không thấy thuyền «quay lại bên phải».
BoatEntrance boatEntrance(double u, double w) {
  final x = u.clamp(0.0, 1.0);
  if (x < boatEntranceSplit) {
    return BoatEntrance(0, 1 - Curves.easeIn.transform(x / boatEntranceSplit));
  }
  final k = ((x - boatEntranceSplit) / (1 - boatEntranceSplit)).clamp(0.0, 1.0);
  return BoatEntrance((1 - Curves.easeOutCubic.transform(k)) * w * 0.3,
      Curves.easeOut.transform(k));
}
