// Vẽ lớp phủ chủ đề bản đồ (F7 mục 7C.4): hoàng hôn (lớp phủ
// cam-hồng + mặt trời thấp) và đêm sao (lớp phủ xanh đậm + sao
// lấp lánh + trăng). Vẽ trên biển, dưới đảo/thuyền. Chỉ dùng
// màu GameColors. Ban ngày = không vẽ gì.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/game_theme.dart';
import 'map_theme_logic.dart';

/// Màu gradient biển theo chủ đề (dùng cho nền biển ở Home).
List<Color> seaGradientFor(String themeId) {
  return switch (themeId) {
    'sunset' => const [Color(0xFFEF6C00), Color(0xFFFFB74D)],
    'night' => const [Color(0xFF0D2B45), Color(0xFF1565A0)],
    'noel_night' => const [Color(0xFF0A2540), Color(0xFF1B4F72)],
    _ => const [GameColors.seaDeep, GameColors.seaLight],
  };
}

/// Lớp phủ chủ đề vẽ tràn khung bản đồ. [t] là thời gian giây cho
/// sao nhấp nháy (0 = tĩnh).
class MapThemeOverlay extends StatelessWidget {
  const MapThemeOverlay({super.key, required this.themeId, this.t = 0});

  final String themeId;
  final double t;

  @override
  Widget build(BuildContext context) {
    if (themeId == defaultMapThemeId) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        painter: _MapThemePainter(themeId, t),
        size: Size.infinite,
      ),
    );
  }
}

class _MapThemePainter extends CustomPainter {
  _MapThemePainter(this.themeId, this.t);

  final String themeId;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    if (themeId == 'sunset') {
      _paintSunset(canvas, size);
    } else if (themeId == 'night') {
      _paintNight(canvas, size);
    } else if (themeId == 'noel_night') {
      _paintNoelNight(canvas, size);
    }
  }

  /// Đêm Noel: nền đêm xanh đậm + sao lấp lánh + chấm trang trí
  /// đỏ/vàng (đèn cây thông) + tuyết trắng rơi ở nửa dưới.
  void _paintNoelNight(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            GameColors.ink.withOpacity(0.30),
            GameColors.seaDeep.withOpacity(0.15),
          ],
        ).createShader(rect),
    );
    // Sao lấp lánh như đêm sao.
    for (var i = 0; i < 36; i++) {
      final x = _rand(i * 11 + 3) * size.width;
      final y = 20 + _rand(i * 17 + 7) * (size.height * 0.55);
      final tw = 0.55 + 0.45 * math.sin(t * 1.7 + i * 1.3);
      final r = 1.2 + _rand(i * 5 + 1) * 1.8;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..color = (i % 4 == 0 ? GameColors.sand : Colors.white)
              .withOpacity((0.35 + 0.5 * tw).clamp(0.0, 1.0)),
      );
    }
    // Đèn trang trí đỏ/vàng xen kẽ (điểm nhấn Noel).
    const ornamentColors = [
      Color(0xFFE53935),
      Color(0xFFFFD54F),
    ];
    for (var i = 0; i < 14; i++) {
      final x = _rand(i * 23 + 9) * size.width;
      final y = 40 + _rand(i * 29 + 4) * (size.height * 0.5);
      canvas.drawCircle(
        Offset(x, y),
        3.0 + _rand(i * 7 + 2) * 2.5,
        Paint()..color = ornamentColors[i % 2].withOpacity(0.9),
      );
    }
    // Tuyết trắng ở nửa dưới khung.
    for (var i = 0; i < 18; i++) {
      final x = _rand(i * 31 + 13) * size.width;
      final y = size.height * 0.55 + _rand(i * 37 + 6) * size.height * 0.4;
      canvas.drawCircle(
        Offset(x, y),
        1.5 + _rand(i * 3 + 8) * 1.5,
        Paint()..color = Colors.white.withOpacity(0.85),
      );
    }
  }

  void _paintSunset(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Lớp phủ ấm cam → hồng nhạt.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            GameColors.accent.withOpacity(0.30),
            const Color(0xFFF48FB1).withOpacity(0.18),
            GameColors.sand.withOpacity(0.10),
          ],
        ).createShader(rect),
    );
    // Mặt trời thấp gần đầu bản đồ + quầng sáng.
    final sunC = Offset(size.width * 0.78, 150);
    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          GameColors.sand.withOpacity(0.55),
          GameColors.accent.withOpacity(0.0),
        ],
      ).createShader(Rect.fromCircle(center: sunC, radius: 110));
    canvas.drawCircle(sunC, 110, glow);
    canvas.drawCircle(sunC, 34, Paint()..color = GameColors.sand);
    canvas.drawCircle(
        sunC, 34, Paint()..color = GameColors.accent.withOpacity(0.35));
    // Ánh nắng lấp lánh trên mặt nước: vài vệt sáng ngắn.
    final glint = Paint()
      ..color = GameColors.sand.withOpacity(0.5)
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 14; i++) {
      final x = _rand(i * 7 + 1) * size.width;
      final y = 60 + _rand(i * 13 + 5) * (size.height - 120);
      final len = 14 + _rand(i * 3 + 2) * 22;
      canvas.drawLine(Offset(x, y), Offset(x + len, y), glint);
    }
  }

  void _paintNight(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    // Lớp phủ xanh đêm.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            GameColors.ink.withOpacity(0.38),
            GameColors.seaDeep.withOpacity(0.22),
          ],
        ).createShader(rect),
    );
    // Trăng khuyết gần đầu bản đồ.
    final moonC = Offset(size.width * 0.18, 130);
    canvas.drawCircle(moonC, 26, Paint()..color = GameColors.sand);
    canvas.drawCircle(
      moonC.translate(12, -6),
      22,
      Paint()..color = const Color(0xFF0D2B45),
    );
    // Sao lấp lánh: vị trí cố định theo hạt giống, độ mờ nhấp nháy
    // theo t (t = 0 thì tĩnh).
    for (var i = 0; i < 48; i++) {
      final x = _rand(i * 11 + 3) * size.width;
      final y = 20 + _rand(i * 17 + 7) * (size.height - 40);
      final tw = 0.55 + 0.45 * math.sin(t * 1.7 + i * 1.3);
      final r = 1.2 + _rand(i * 5 + 1) * 1.8;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()
          ..color = (i % 4 == 0 ? GameColors.sand : Colors.white)
              .withOpacity((0.35 + 0.5 * tw).clamp(0.0, 1.0)),
      );
    }
  }

  /// Số giả ngẫu nhiên ổn định 0..1 theo hạt giống nguyên.
  double _rand(int seed) {
    var x = seed * 1103515245 + 12345;
    x = (x >> 16) & 0x7fff;
    return x / 0x7fff;
  }

  @override
  bool shouldRepaint(_MapThemePainter old) =>
      old.themeId != themeId || old.t != t;
}

/// Ảnh xem trước nhỏ của chủ đề (thẻ trong cửa hàng): gradient
/// biển + lớp phủ thu nhỏ.
class MapThemePreview extends StatelessWidget {
  const MapThemePreview({super.key, required this.themeId});

  final String themeId;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Stack(
        fit: StackFit.expand,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: seaGradientFor(themeId),
              ),
            ),
          ),
          MapThemeOverlay(themeId: themeId),
        ],
      ),
    );
  }
}
