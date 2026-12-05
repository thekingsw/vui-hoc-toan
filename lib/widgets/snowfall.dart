import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Hiệu ứng tuyết rơi theo event (phase event): hạt tuyết trắng rơi
/// chậm + đung đưa ngang, vẽ bằng CustomPaint, không chặn chạm
/// (IgnorePointer). reduce_effects=1 thì không hiện (nơi gọi tự tắt
/// bằng cách không dựng widget này).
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

class _SnowPainter extends CustomPainter {
  _SnowPainter({required this.t, required this.count});

  /// 0..1, lặp vòng 12 giây.
  final double t;
  final int count;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()..color = Colors.white;
    for (var i = 0; i < count; i++) {
      // Vị trí xác định theo i (seed cố định) để test ổn định.
      final seed = i * 2654435761 % 1000 / 1000.0;
      final seed2 = (i * 40503 + 7) % 1000 / 1000.0;
      final radius = 1.5 + seed2 * 2.5;
      final speed = 0.5 + seed2 * 0.8; // vòng/giây tương đối
      final yFrac = (seed + t * speed) % 1.0;
      final sway = math.sin((t * 2 + seed * 6.28) * math.pi) * 12;
      final x = seed * size.width + sway;
      final y = yFrac * (size.height + 20) - 10;
      paint.color = Colors.white.withOpacity(0.55 + seed2 * 0.4);
      canvas.drawCircle(Offset(x, y), radius, paint);
    }
  }

  @override
  bool shouldRepaint(_SnowPainter old) => old.t != t || old.count != count;
}
