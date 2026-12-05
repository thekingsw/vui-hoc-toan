import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game_image.dart';
import '../game/minigame/reindeer_logic.dart';
import '../theme/game_theme.dart';

/// Xe tuần lộc bay qua bản đồ theo event: cứ 25–35 giây bay ngang
/// một lượt (~6 giây), hướng xen kẽ, kèm vệt sao lấp lánh phía sau.
/// Không chặn chạm (IgnorePointer). reduce_effects=1 thì nơi gọi
/// không dựng widget này.
class ReindeerFlyby extends StatefulWidget {
  const ReindeerFlyby({
    super.key,
    required this.assetPath,
    this.initialDelay,
  });

  /// Đường dẫn ảnh xe tuần lộc trong gói asset tải về.
  final String assetPath;

  /// Khoảng chờ trước lượt bay đầu tiên (mặc định theo chu kỳ
  /// 25–35 giây); test/render truyền Duration.zero để bay ngay.
  final Duration? initialDelay;

  @override
  State<ReindeerFlyby> createState() => _ReindeerFlybyState();
}

class _ReindeerFlybyState extends State<ReindeerFlyby>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flight;
  Timer? _timer;
  final math.Random _rng = math.Random();
  int _flightIndex = 0;
  bool _flying = false;

  @override
  void initState() {
    super.initState();
    _flight = AnimationController(
      vsync: this,
      duration: const Duration(seconds: reindeerFlightSeconds),
    )..addStatusListener((status) {
        if (status == AnimationStatus.completed) {
          setState(() => _flying = false);
          _scheduleNext();
        }
      });
    _timer = Timer(
      widget.initialDelay ??
          Duration(seconds: reindeerNextDelaySeconds(_rng)),
      _startFlight,
    );
  }

  void _scheduleNext() {
    _timer?.cancel();
    _timer =
        Timer(Duration(seconds: reindeerNextDelaySeconds(_rng)), _startFlight);
  }

  void _startFlight() {
    if (!mounted) return;
    setState(() => _flying = true);
    _flight.forward(from: 0);
    _flightIndex++;
  }

  @override
  void dispose() {
    _timer?.cancel();
    _flight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_flying) return const SizedBox.shrink();
    // Lượt vừa bắt đầu đã tăng _flightIndex nên hướng của lượt
    // hiện tại là lượt (index - 1).
    final fliesRight = reindeerFliesRight(_flightIndex - 1);
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          const sleighW = 190.0;
          const sleighH = 95.0;
          final top = h * 0.16;
          return AnimatedBuilder(
            animation: _flight,
            builder: (context, _) {
              final u = _flight.value;
              final cx = reindeerXFraction(u, fliesRight: fliesRight) * w;
              final bob = math.sin(u * math.pi * 4) * 5;
              return Stack(
                children: [
                  // Vệt sao lấp lánh phía sau xe.
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _TrailPainter(
                        u: u,
                        fliesRight: fliesRight,
                        centerY: top + sleighH / 2 + bob,
                      ),
                    ),
                  ),
                  Positioned(
                    left: cx - sleighW / 2,
                    top: top + bob,
                    child: Transform.scale(
                      // Ảnh gốc xe hướng sang trái: bay sang phải
                      // thì lật ngang.
                      scaleX: fliesRight ? -1 : 1,
                      child: GameImage(
                        assetPath: widget.assetPath,
                        width: sleighW,
                        height: sleighH,
                        fallback: const Icon(Icons.card_giftcard,
                            size: 64, color: GameColors.accent),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}

/// Vệt sao phía sau xe: 7 ngôi sao nhỏ lùi dần ngược hướng bay,
/// mờ dần theo [reindeerTrailOpacity], nhấp nháy nhẹ theo pha.
class _TrailPainter extends CustomPainter {
  _TrailPainter({
    required this.u,
    required this.fliesRight,
    required this.centerY,
  });

  final double u;
  final bool fliesRight;
  final double centerY;

  @override
  void paint(Canvas canvas, Size size) {
    final dir = fliesRight ? 1.0 : -1.0;
    final cx = reindeerXFraction(u, fliesRight: fliesRight) * size.width;
    for (var i = 1; i <= 7; i++) {
      final behind = i * 0.035;
      final opacity = reindeerTrailOpacity(behind);
      if (opacity <= 0) continue;
      final x = cx - dir * (70 + i * 22);
      final y = centerY + math.sin(u * 12 + i * 1.7) * 7;
      final twinkle = 0.7 + 0.3 * math.sin(u * 25 + i * 2.3);
      final paint = Paint()
        ..color = const Color(0xFFFFE082)
            .withOpacity((opacity * twinkle).clamp(0.0, 1.0));
      _drawSparkle(canvas, Offset(x, y), 5.5 - i * 0.45, paint);
    }
  }

  void _drawSparkle(Canvas canvas, Offset c, double r, Paint paint) {
    if (r <= 0.5) return;
    final path = Path()
      ..moveTo(c.dx, c.dy - r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
      ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
      ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
      ..close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_TrailPainter old) =>
      old.u != u || old.fliesRight != fliesRight || old.centerY != centerY;
}
