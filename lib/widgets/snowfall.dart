import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// Hiệu ứng tuyết rơi theo event (phase event): 3 lớp hạt cho cảm
/// giác chiều sâu tự nhiên —
/// - lớp xa: hạt nhỏ (1,5–2,5 dp), mờ 0,35, rơi chậm;
/// - lớp giữa: hạt 2,5–3,5 dp, mờ 0,6, rơi vừa;
/// - lớp gần: hạt 3,5–5 dp, mờ 0,9, rơi nhanh hơn + vệt mờ nhẹ
///   (blur) như hạt tuyết sát mắt.
/// Mỗi hạt đung đưa ngang theo sin lệch pha riêng. Vẽ bằng
/// CustomPaint, không chặn chạm (IgnorePointer). reduce_effects=1
/// thì không hiện (nơi gọi tự tắt bằng cách không dựng widget này).
class Snowfall extends StatefulWidget {
  const Snowfall({super.key, this.flakeCount = 60});

  final int flakeCount;

  @override
  State<Snowfall> createState() => _SnowfallState();
}

class _SnowfallState extends State<Snowfall>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _ctrl,
        builder: (_, __) => CustomPaint(
          size: Size.infinite,
          painter: _SnowPainter(t: _ctrl.value, count: widget.flakeCount),
        ),
      ),
    );
  }
}

/// Một lớp hạt tuyết: khoảng bán kính (dp), độ mờ, khoảng tốc độ
/// rơi (vòng/giây tương đối), biên độ đung đưa ngang (dp) và mức
/// blur (0 = không blur).
class _SnowLayer {
  const _SnowLayer({
    required this.minRadius,
    required this.maxRadius,
    required this.opacity,
    required this.minSpeed,
    required this.maxSpeed,
    required this.swayAmp,
    required this.blur,
    required this.share,
  });

  final double minRadius;
  final double maxRadius;
  final double opacity;
  final double minSpeed;
  final double maxSpeed;
  final double swayAmp;
  final double blur;

  /// Tỉ lệ hạt thuộc lớp này trong tổng số hạt.
  final double share;
}

const _layers = <_SnowLayer>[
  // Xa: nhỏ, mờ, chậm, đung đưa ít.
  _SnowLayer(
    minRadius: 0.75,
    maxRadius: 1.25,
    opacity: 0.35,
    minSpeed: 0.35,
    maxSpeed: 0.6,
    swayAmp: 8,
    blur: 0,
    share: 0.45,
  ),
  // Giữa: vừa.
  _SnowLayer(
    minRadius: 1.25,
    maxRadius: 1.75,
    opacity: 0.6,
    minSpeed: 0.6,
    maxSpeed: 0.95,
    swayAmp: 12,
    blur: 0,
    share: 0.35,
  ),
  // Gần: to, rõ, nhanh, đung đưa nhiều + vệt mờ nhẹ.
  _SnowLayer(
    minRadius: 1.75,
    maxRadius: 2.5,
    opacity: 0.9,
    minSpeed: 0.95,
    maxSpeed: 1.4,
    swayAmp: 18,
    blur: 1.2,
    share: 0.2,
  ),
];

class _SnowPainter extends CustomPainter {
  _SnowPainter({required this.t, required this.count});

  /// 0..1, lặp vòng 12 giây.
  final double t;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    var index = 0;
    for (final layer in _layers) {
      final layerCount = (count * layer.share).round();
      final paint = Paint()
        ..color = Colors.white.withOpacity(layer.opacity);
      if (layer.blur > 0) {
        paint.maskFilter =
            ui.MaskFilter.blur(ui.BlurStyle.normal, layer.blur);
      }
      for (var i = 0; i < layerCount; i++, index++) {
        // Vị trí xác định theo chỉ số hạt (seed cố định) để test
        // ổn định; mỗi hạt có pha đung đưa riêng.
        final seed = index * 2654435761 % 1000 / 1000.0;
        final seed2 = (index * 40503 + 7) % 1000 / 1000.0;
        final seed3 = (index * 196613 + 13) % 1000 / 1000.0;
        final radius = layer.minRadius +
            seed2 * (layer.maxRadius - layer.minRadius);
        final speed =
            layer.minSpeed + seed3 * (layer.maxSpeed - layer.minSpeed);
        final yFrac = (seed + t * speed) % 1.0;
        final phase = seed * 6.283;
        final sway = math.sin(t * 6.283 * 2 + phase) * layer.swayAmp +
            math.sin(t * 6.283 * 5 + phase * 1.7) * layer.swayAmp * 0.3;
        final x = seed * size.width + sway;
        final y = yFrac * (size.height + 24) - 12;
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.t != t || old.count != count;
}
