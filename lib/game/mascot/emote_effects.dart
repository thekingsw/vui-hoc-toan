import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/game_theme.dart';

/// Hiệu ứng hoạt cảnh linh vật (F9 mục 3.4): vẽ bằng CustomPaint,
/// không thêm thư viện. Mọi widget nhận thời gian đã chuẩn hóa và
/// cỡ linh vật, không tự chạy đồng hồ.

/// Vẽ một ngôi sao 4 cánh (✦) tâm [c], bán kính [r].
void drawSparkle(Canvas canvas, Offset c, double r, Paint paint) {
  final path = Path()
    ..moveTo(c.dx, c.dy - r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx + r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy + r)
    ..quadraticBezierTo(c.dx, c.dy, c.dx - r, c.dy)
    ..quadraticBezierTo(c.dx, c.dy, c.dx, c.dy - r)
    ..close();
  canvas.drawPath(path, paint);
}

/// Vòng 8 ngôi sao tỏa ra: bán kính 0,1 → 0,45 × cỡ, mờ dần.
/// [u] ∈ [0,1] tương ứng 0,5 s.
class StarRing extends StatelessWidget {
  const StarRing({super.key, required this.u, required this.size});

  final double u;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (u <= 0 || u >= 1) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        size: Size(size, size),
        painter: _StarRingPainter(u, size),
      ),
    );
  }
}

class _StarRingPainter extends CustomPainter {
  _StarRingPainter(this.u, this.size);

  final double u;
  final double size;

  static const _colors = [
    GameColors.accent,
    GameColors.sand,
    Colors.white,
  ];

  @override
  void paint(Canvas canvas, Size s) {
    final center = Offset(s.width / 2, s.height / 2);
    final radius = size * (0.1 + 0.35 * u);
    for (var i = 0; i < 8; i++) {
      final angle = i * math.pi / 4;
      final c = Offset(
        center.dx + radius * math.cos(angle),
        center.dy + radius * math.sin(angle),
      );
      final paint = Paint()
        ..color = _colors[i % 3].withOpacity((1 - u).clamp(0.0, 1.0));
      drawSparkle(canvas, c, size * 0.07, paint);
    }
  }

  @override
  bool shouldRepaint(_StarRingPainter old) => old.u != u;
}

/// Ba ngôi sao ✦ bật lần lượt (cool): ở (0,30; 0,28), (0,60; 0,24),
/// (0,45; 0,15) trong vùng linh vật; mỗi cái to 0 → 1 → 0 trong
/// 0,4 s, bật cách nhau 0,1 s. [u] là tiến độ của cool (1,6 s).
class SparkleStars extends StatelessWidget {
  const SparkleStars({super.key, required this.u, required this.size});

  final double u;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size(size, size),
        painter: _SparkleStarsPainter(u, size),
      ),
    );
  }
}

class _SparkleStarsPainter extends CustomPainter {
  _SparkleStarsPainter(this.u, this.size);

  final double u;
  final double size;

  static const _spots = [
    Offset(0.30, 0.28),
    Offset(0.60, 0.24),
    Offset(0.45, 0.15),
  ];
  static const _starts = [0.4, 0.5, 0.6];
  static const _dur = 0.4 / 1.6; // 0,4 s trong 1,6 s của cool

  @override
  void paint(Canvas canvas, Size s) {
    for (var i = 0; i < 3; i++) {
      final local = (u - _starts[i]) / _dur;
      if (local <= 0 || local >= 1) continue;
      final scale = math.sin(local * math.pi);
      final c = Offset(_spots[i].dx * s.width, _spots[i].dy * s.height);
      final paint = Paint()
        ..color = GameColors.accent.withOpacity(scale.clamp(0.0, 1.0));
      drawSparkle(canvas, c, size * 0.1 * scale, paint);
    }
  }

  @override
  bool shouldRepaint(_SparkleStarsPainter old) => old.u != u;
}

/// Nốt nhạc trồi lên (dance): mỗi 0,3 s một nốt, so le trái/phải,
/// trồi 0,25 × cỡ và mờ dần. [t] tính bằng giây.
class MusicNotes extends StatelessWidget {
  const MusicNotes({super.key, required this.t, required this.size});

  final double t;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size(size, size),
        painter: _MusicNotesPainter(t, size),
      ),
    );
  }
}

class _MusicNotesPainter extends CustomPainter {
  _MusicNotesPainter(this.t, this.size);

  final double t;
  final double size;

  void _note(Canvas canvas, Offset base, double r, Color color, bool double_) {
    final paint = Paint()..color = color;
    // Đầu nốt (elip nghiêng).
    canvas.save();
    canvas.translate(base.dx, base.dy);
    canvas.rotate(-0.35);
    canvas.drawOval(
      Rect.fromCenter(center: Offset.zero, width: r * 1.3, height: r),
      paint,
    );
    canvas.restore();
    // Thân nốt.
    final stemTop = Offset(base.dx + r * 0.55, base.dy - r * 2.2);
    canvas.drawLine(
      Offset(base.dx + r * 0.55, base.dy - r * 0.2),
      stemTop,
      Paint()
        ..color = color
        ..strokeWidth = r * 0.28,
    );
    if (double_) {
      // Nốt thứ hai + thanh ngang.
      final base2 = Offset(base.dx + r * 1.7, base.dy - r * 0.3);
      canvas.save();
      canvas.translate(base2.dx, base2.dy);
      canvas.rotate(-0.35);
      canvas.drawOval(
        Rect.fromCenter(center: Offset.zero, width: r * 1.3, height: r),
        paint,
      );
      canvas.restore();
      final stemTop2 = Offset(base2.dx + r * 0.55, base2.dy - r * 2.2);
      canvas.drawLine(
        Offset(base2.dx + r * 0.55, base2.dy - r * 0.2),
        stemTop2,
        Paint()
          ..color = color
          ..strokeWidth = r * 0.28,
      );
      canvas.drawLine(
        stemTop,
        stemTop2,
        Paint()
          ..color = color
          ..strokeWidth = r * 0.5,
      );
    } else {
      // Cờ nốt đơn.
      final flag = Path()
        ..moveTo(stemTop.dx, stemTop.dy)
        ..quadraticBezierTo(
            stemTop.dx + r * 0.9, stemTop.dy + r * 0.4, stemTop.dx + r * 0.7,
            stemTop.dy + r * 1.1)
        ..quadraticBezierTo(
            stemTop.dx + r * 0.3, stemTop.dy + r * 0.6, stemTop.dx,
            stemTop.dy + r * 0.7)
        ..close();
      canvas.drawPath(flag, paint);
    }
  }

  @override
  void paint(Canvas canvas, Size s) {
    final count = (t / 0.3).floor() + 1;
    for (var i = 0; i < count; i++) {
      final local = (t - i * 0.3) / 0.9; // mỗi nốt sống 0,9 s
      if (local < 0 || local > 1) continue;
      final left = i.isEven;
      final x = s.width * (left ? 0.22 : 0.68);
      final y = s.height * 0.55 - size * 0.25 * local;
      final color = (left ? GameColors.seaDeep : GameColors.accent)
          .withOpacity((1 - local).clamp(0.0, 1.0));
      _note(canvas, Offset(x, y), size * 0.06, color, i % 3 == 2);
    }
  }

  @override
  bool shouldRepaint(_MusicNotesPainter old) => old.t != t;
}

/// Bong bóng «…» (browse): 3 chấm hiện lần lượt cách 0,25 s
/// ở (0,70; 0,10). [t] tính bằng giây.
class ThoughtDots extends StatelessWidget {
  const ThoughtDots({super.key, required this.t, required this.size});

  final double t;
  final double size;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size(size, size),
        painter: _ThoughtDotsPainter(t, size),
      ),
    );
  }
}

class _ThoughtDotsPainter extends CustomPainter {
  _ThoughtDotsPainter(this.t, this.size);

  final double t;
  final double size;

  @override
  void paint(Canvas canvas, Size s) {
    final cx = s.width * 0.70;
    final cy = s.height * 0.10;
    // Bong bóng nền.
    final bubble = Paint()..color = Colors.white.withOpacity(0.95);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(
            center: Offset(cx, cy), width: size * 0.34, height: size * 0.16),
        Radius.circular(size * 0.08),
      ),
      bubble,
    );
    final dot = Paint()..color = GameColors.seaDeep;
    for (var i = 0; i < 3; i++) {
      if (t < i * 0.25) continue;
      canvas.drawCircle(
        Offset(cx + (i - 1) * size * 0.09, cy),
        size * 0.028,
        dot,
      );
    }
  }

  @override
  bool shouldRepaint(_ThoughtDotsPainter old) => old.t != t;
}

/// Vệt sáng chéo quét qua ảnh (cool): dải trắng độ mờ 0,8 rộng 0,3
/// trượt từ −0,3 đến 1,3 trong đoạn u ∈ [0,35; 0,6] của cool.
class ShineSweep extends StatelessWidget {
  const ShineSweep({super.key, required this.u, required this.child});

  final double u;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (u < 0.35 || u > 0.6) return child;
    final p = -0.3 + 1.6 * ((u - 0.35) / 0.25);
    return ShaderMask(
      blendMode: BlendMode.srcATop,
      shaderCallback: (bounds) {
        return LinearGradient(
          begin: const Alignment(-1, -0.6),
          end: const Alignment(1, 0.6),
          colors: [
            Colors.white.withOpacity(0),
            Colors.white.withOpacity(0.8),
            Colors.white.withOpacity(0),
          ],
          stops: [p - 0.15, p, p + 0.15],
        ).createShader(bounds);
      },
      child: child,
    );
  }
}
