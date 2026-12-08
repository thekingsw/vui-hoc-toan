import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../providers/app_providers.dart';
import '../../theme/game_theme.dart';
import '../map/boat_scene.dart';
import '../mascot/emote_effects.dart';
import '../mascot/mascot_controller.dart';
import 'boat_entrance.dart';
import 'loadout.dart';
import 'shop_items.dart';

/// Sân khấu cửa hàng hợp nhất (F9 mục 2.2): luôn đủ trang phục +
/// thuyền + cờ cùng lúc. Linh vật mặc đồ đang thử đứng trong
/// thuyền; cờ cắm trên bãi cát bên phải.
///
/// Tọa độ nghỉ của thuyền tách hẳn khỏi offset hoạt cảnh (anh chốt
/// 30/11): tâm thuyền nghỉ ở [boatRestCx] chiều rộng sân khấu (bên
/// trái), hoạt cảnh vào chỉ cộng offset tạm thời lên tọa độ nghỉ
/// này và kết thúc với offset = 0 — thuyền luôn dừng ở bên trái.
const boatRestCx = 0.30;
class ShopStage extends StatefulWidget {
  const ShopStage({
    super.key,
    required this.preview,
    required this.controller,
    required this.defaultBoat,
    this.animate = true,
  });

  final Loadout preview;
  final MascotController controller;
  final ShopItem defaultBoat;
  final bool animate;

  @override
  State<ShopStage> createState() => _ShopStageState();
}

class _ShopStageState extends State<ShopStage>
    with TickerProviderStateMixin {
  late final AnimationController _waves;
  late final AnimationController _boatIn;
  late final AnimationController _flagIn;
  late final AnimationController _pop;
  late final AnimationController _ring;

  /// Phần vừa đổi để vòng sao tỏa quanh nó: 0 thuyền, 1 cờ, 2 linh vật.
  int _ringTarget = 0;

  @override
  void initState() {
    super.initState();
    _waves = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    );
    _boatIn = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 470),
      // Bắt đầu ở mốc mờ hẳn: lần mở đầu hiện từ phải trượt trái.
      // Tắt hoạt cảnh (test) thì đứng luôn ở vị trí nghỉ.
      value: widget.animate ? boatEntranceSplit : 1,
    );
    _flagIn = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
      value: 1,
    );
    _pop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
      value: 1,
    );
    _ring = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
      value: 1,
    );
    if (widget.animate) {
      _waves.repeat();
      // Xuất hiện: thuyền + linh vật ở bên phải, trượt sang trái
      // rồi dừng hẳn ở vị trí nghỉ (anh chốt 29/11).
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _boatIn.forward();
      });
    }
  }

  /// Phát hoạt cảnh thuyền vào: mờ dần tại chỗ rồi hiện ở phải
  /// trượt trái (cú nhảy dx xảy ra lúc opacity = 0). Đang trượt vào
  /// dở thì để chạy hết, KHÔNG khởi động lại (tránh nhảy).
  void _playBoatEntrance() {
    if (_boatIn.isAnimating && _boatIn.value > boatEntranceSplit) return;
    _boatIn.forward(from: 0);
  }

  @override
  void didUpdateWidget(ShopStage old) {
    super.didUpdateWidget(old);
    if (!widget.animate) return;
    if (old.preview.boat?.id != widget.preview.boat?.id) {
      _playBoatEntrance();
      _ringTarget = 0;
      _ring.forward(from: 0);
    }
    if (old.preview.flag?.id != widget.preview.flag?.id) {
      _flagIn.forward(from: 0);
      _ringTarget = 1;
      _ring.forward(from: 0);
    }
    final oldAcc = old.preview.accessories.map((a) => a.id).join(',');
    final newAcc = widget.preview.accessories.map((a) => a.id).join(',');
    if (oldAcc != newAcc) {
      // Đổi phụ kiện (mũ...): cáo nảy nhẹ + vòng sao quanh cáo,
      // không trượt thuyền như đổi trang phục.
      _pop.forward(from: 0);
      _ringTarget = 2;
      _ring.forward(from: 0);
    }
    if (old.preview.outfit.id != widget.preview.outfit.id) {
      // Đổi trang phục cũng trượt từ phải sang trái như đổi thuyền
      // (anh chốt 29/11), dừng ở vị trí nghỉ bên trái.
      _playBoatEntrance();
      _pop.forward(from: 0);
      _ringTarget = 2;
      _ring.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _waves.dispose();
    _boatIn.dispose();
    _flagIn.dispose();
    _pop.dispose();
    _ring.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, c) {
        final w = c.maxWidth;
        final h = c.maxHeight;
        final boat = widget.preview.boat ?? widget.defaultBoat;
        // Thuyền không rộng quá 58% sân khấu để khi nghỉ ở tâm
        // boatRestCx vẫn nằm hẳn phía trái, không tràn mép trái.
        final boatSize = math.min(h * 0.86, w * 0.58);
        return Container(
          // Ép sân khấu lấp đầy khung được cho: Stack toàn Positioned
          // nên không tự mở rộng — trong Column nó co chiều rộng về 0
          // làm mọi tọa độ tính theo w sai lệch (thuyền lệch phải
          // trên máy thật dù test constraints chặt vẫn đúng).
          width: double.infinity,
          height: double.infinity,
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFFB3E5FC), Color(0xFFE1F5FE)],
            ),
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Sóng trôi ngang chậm.
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _waves,
                  builder: (_, __) => CustomPaint(
                    painter: _WavesPainter(_waves.value * 60 * 12),
                  ),
                ),
              ),
              // Mây.
              Positioned(
                left: w * 0.06,
                top: h * 0.06,
                child: _cloud(w * 0.16),
              ),
              Positioned(
                left: w * 0.55,
                top: h * 0.03,
                child: _cloud(w * 0.12),
              ),
              // Bãi cát bên phải.
              Positioned(
                left: w * 0.80 - w * 0.17,
                bottom: h * 0.04,
                child: Container(
                  width: w * 0.34,
                  height: h * 0.16,
                  decoration: const BoxDecoration(
                    color: GameColors.sand,
                    borderRadius:
                        BorderRadius.all(Radius.elliptical(120, 30)),
                  ),
                ),
              ),
              // Cờ cắm trên bãi cát.
              Positioned(
                left: w * 0.80 - h * 0.25,
                bottom: h * 0.10,
                child: AnimatedBuilder(
                  animation: _flagIn,
                  builder: (_, child) {
                    final k = Curves.easeOutBack.transform(_flagIn.value);
                    return Transform.translate(
                      offset: Offset(0, -20 * (1 - k)),
                      child: child,
                    );
                  },
                  child: IslandFlag(
                    size: h * 0.5,
                    flagAsset: widget.preview.flag?.asset,
                    animate: widget.animate,
                  ),
                ),
              ),
              // Bóng dưới thuyền (đi theo thuyền khi trượt vào).
              Positioned(
                left: w * boatRestCx - boatSize * 0.4,
                bottom: h * 0.02,
                child: AnimatedBuilder(
                  animation: _boatIn,
                  builder: (_, child) {
                    final e = boatEntrance(_boatIn.value, w);
                    return Opacity(
                      opacity: e.opacity,
                      child: Transform.translate(
                        offset: Offset(e.dx, 0),
                        child: child,
                      ),
                    );
                  },
                  child: Container(
                    width: boatSize * 0.8,
                    height: h * 0.06,
                    decoration: BoxDecoration(
                      color: GameColors.seaDeep.withOpacity(0.18),
                      borderRadius:
                          const BorderRadius.all(Radius.elliptical(120, 20)),
                    ),
                  ),
                ),
              ),
              // Thuyền + linh vật mặc đồ đang thử.
              Positioned(
                left: w * boatRestCx - boatSize / 2,
                bottom: h * 0.03,
                child: AnimatedBuilder(
                  animation: Listenable.merge([_boatIn, _pop]),
                  builder: (_, child) {
                    final e = boatEntrance(_boatIn.value, w);
                    final scale = 1.06 - 0.06 * _pop.value;
                    return Opacity(
                      opacity: e.opacity,
                      child: Transform.translate(
                        offset: Offset(e.dx, 0),
                        child: Transform.scale(scale: scale, child: child),
                      ),
                    );
                  },
                  child: BoatScene(
                    boat: boat,
                    size: boatSize,
                    outfit: widget.preview.outfit,
                    accessories: widget.preview.accessories,
                    mood: MascotMood.happy,
                    animate: widget.animate,
                    controller: widget.controller,
                  ),
                ),
              ),
              // Vòng sao tỏa quanh phần vừa đổi (F9 mục 2.2).
              AnimatedBuilder(
                animation: _ring,
                builder: (_, __) {
                  if (_ring.value >= 1) return const SizedBox.shrink();
                  final (cx, cy, ringSize) = switch (_ringTarget) {
                    1 => (w * 0.80, h * 0.55, h * 0.6),
                    2 => (
                        w * boatRestCx - boatSize / 2 + boatSize * 0.44,
                        h * 0.45,
                        boatSize * 0.8
                      ),
                    _ => (w * boatRestCx, h * 0.5, boatSize),
                  };
                  return Positioned(
                    left: cx - ringSize / 2,
                    top: cy - ringSize / 2,
                    child: StarRing(u: _ring.value, size: ringSize),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _cloud(double width) {
    return Container(
      width: width,
      height: width * 0.38,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.85),
        borderRadius: BorderRadius.all(Radius.elliptical(width, width * 0.4)),
      ),
    );
  }
}

class _WavesPainter extends CustomPainter {
  _WavesPainter(this.shift);

  final double shift;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = GameColors.seaLight.withOpacity(0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var row = 0; row < 3; row++) {
      final y = size.height * (0.72 + row * 0.09);
      final path = Path();
      for (var x = -20.0; x <= size.width + 20; x += 8) {
        final yy = y + math.sin((x + shift * (1 + row * 0.3)) / 28) * 3;
        if (x == -20) {
          path.moveTo(x, yy);
        } else {
          path.lineTo(x, yy);
        }
      }
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_WavesPainter old) => old.shift != shift;
}
