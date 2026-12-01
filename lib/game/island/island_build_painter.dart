// Vẽ đảo nhà của bé bằng CustomPaint (F7 mục 7C.3): đảo cát + cỏ,
// 5 công trình ở vị trí cố định; cấp càng cao càng thêm chi tiết
// (hải đăng sáng đèn, cầu tàu dài hơn, vườn dừa nhiều cây...).

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/game_theme.dart';

/// Vị trí (tỉ lệ 0..1 của khung vẽ) của từng công trình trên đảo.
const islandBuildingSpots = <String, Offset>{
  'lighthouse': Offset(0.14, 0.30),
  'pier': Offset(0.52, 0.72),
  'coconut_garden': Offset(0.82, 0.36),
  'fish_stall': Offset(0.66, 0.60),
  'dolphin_playground': Offset(0.30, 0.58),
};

/// Tranh đảo nhà: [levels] là cấp của từng công trình (0 = chưa xây,
/// vẽ bóng mờ gợi ý chỗ xây).
class IslandHomePainter extends CustomPainter {
  const IslandHomePainter({required this.levels});

  final Map<String, int> levels;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Biển.
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = GameColors.seaLight,
    );
    // Sóng lăn tăn.
    final wave = Paint()
      ..color = Colors.white.withOpacity(0.35)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;
    for (var i = 0; i < 5; i++) {
      final y = h * (0.12 + i * 0.2);
      final path = Path()..moveTo(0, y);
      for (var x = 0.0; x <= w; x += w / 8) {
        path.quadraticBezierTo(
            x + w / 16, y - 4, x + w / 8, y);
      }
      canvas.drawPath(path, wave);
    }

    // Đảo: cát vàng + cỏ xanh ở giữa.
    final islandRect = Rect.fromCenter(
      center: Offset(w * 0.5, h * 0.52),
      width: w * 0.94,
      height: h * 0.78,
    );
    canvas.drawOval(islandRect, Paint()..color = GameColors.sand);
    canvas.drawOval(
      islandRect.deflate(w * 0.07),
      Paint()..color = GameColors.grass,
    );

    // Công trình.
    _lighthouse(canvas, _spot('lighthouse', size), levels['lighthouse'] ?? 0, w);
    _pier(canvas, _spot('pier', size), levels['pier'] ?? 0, w);
    _coconutGarden(
        canvas, _spot('coconut_garden', size), levels['coconut_garden'] ?? 0, w);
    _fishStall(canvas, _spot('fish_stall', size), levels['fish_stall'] ?? 0, w);
    _dolphinPlayground(canvas, _spot('dolphin_playground', size),
        levels['dolphin_playground'] ?? 0, w);
  }

  Offset _spot(String id, Size size) {
    final o = islandBuildingSpots[id] ?? const Offset(0.5, 0.5);
    return Offset(o.dx * size.width, o.dy * size.height);
  }

  /// Bóng mờ gợi ý chỗ xây khi chưa có công trình.
  void _ghost(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = Colors.white.withOpacity(0.35)
        ..style = PaintingStyle.fill,
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = GameColors.mystery.withOpacity(0.6)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  void _lighthouse(Canvas canvas, Offset c, int level, double w) {
    final u = w * 0.05; // đơn vị cỡ
    if (level <= 0) {
      _ghost(canvas, c, u * 1.6);
      return;
    }
    final bodyW = u * 1.2;
    final bodyH = u * (2.2 + level * 0.5);
    final base = Offset(c.dx, c.dy + bodyH / 2);
    // Thân tháp sọc trắng/đỏ.
    final body = Rect.fromLTWH(
        base.dx - bodyW / 2, base.dy - bodyH, bodyW, bodyH);
    canvas.drawRect(body, Paint()..color = Colors.white);
    final stripe = Paint()..color = const Color(0xFFE53935);
    for (var i = 0; i < level + 1; i++) {
      final y = body.top + bodyH * (i + 0.5) / (level + 1);
      canvas.drawRect(
          Rect.fromLTWH(body.left, y - bodyH * 0.08, bodyW, bodyH * 0.16),
          stripe);
    }
    // Mái + đèn.
    final roof = Path()
      ..moveTo(body.left - u * 0.15, body.top)
      ..lineTo(base.dx, body.top - u * 0.7)
      ..lineTo(body.right + u * 0.15, body.top)
      ..close();
    canvas.drawPath(roof, Paint()..color = GameColors.seaDeep);
    final lampC = Offset(base.dx, body.top - u * 0.1);
    canvas.drawCircle(lampC, u * 0.28, Paint()..color = GameColors.accent);
    if (level >= 2) {
      // Tia sáng khi nâng cấp.
      final beam = Paint()
        ..color = GameColors.sand.withOpacity(0.55)
        ..strokeWidth = u * 0.35
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(lampC, lampC + Offset(u * 2.2, -u * 0.6), beam);
      canvas.drawLine(lampC, lampC + Offset(-u * 2.2, -u * 0.6), beam);
    }
    if (level >= 3) {
      canvas.drawCircle(lampC, u * 0.55,
          Paint()..color = GameColors.sand.withOpacity(0.35));
    }
  }

  void _pier(Canvas canvas, Offset c, int level, double w) {
    final u = w * 0.05;
    if (level <= 0) {
      _ghost(canvas, c, u * 1.6);
      return;
    }
    final len = u * (2.4 + level * 0.8);
    final deck = Rect.fromLTWH(c.dx - len / 2, c.dy, len, u * 0.35);
    canvas.drawRect(deck, Paint()..color = const Color(0xFF8D6E63));
    // Cọc cầu.
    final post = Paint()..color = const Color(0xFF6D4C41);
    for (var i = 0; i < 2 + level; i++) {
      final x = deck.left + len * (i + 0.5) / (2 + level);
      canvas.drawRect(
          Rect.fromLTWH(x - u * 0.08, deck.bottom, u * 0.16, u * 0.7), post);
    }
    if (level >= 2) {
      // Đèn treo cuối cầu.
      canvas.drawCircle(Offset(deck.right - u * 0.2, deck.top - u * 0.25),
          u * 0.18, Paint()..color = GameColors.accent);
    }
    if (level >= 3) {
      // Thuyền nhỏ đậu cạnh cầu.
      final boat = Path()
        ..moveTo(deck.left - u * 0.2, deck.bottom + u * 0.8)
        ..lineTo(deck.left + u * 1.2, deck.bottom + u * 0.8)
        ..lineTo(deck.left + u * 1.0, deck.bottom + u * 1.25)
        ..lineTo(deck.left, deck.bottom + u * 1.25)
        ..close();
      canvas.drawPath(boat, Paint()..color = GameColors.seaDeep);
    }
  }

  void _coconutGarden(Canvas canvas, Offset c, int level, double w) {
    final u = w * 0.05;
    if (level <= 0) {
      _ghost(canvas, c, u * 1.6);
      return;
    }
    final trees = 1 + level; // cấp 1: 2 cây, cấp 3: 4 cây
    for (var i = 0; i < trees; i++) {
      final dx = (i - (trees - 1) / 2) * u * 0.9;
      final base = Offset(c.dx + dx, c.dy + u * 0.8);
      final top = Offset(base.dx + u * 0.25, base.dy - u * 1.7);
      // Thân cong.
      final trunk = Path()
        ..moveTo(base.dx, base.dy)
        ..quadraticBezierTo(base.dx + u * 0.1, base.dy - u * 0.9, top.dx, top.dy);
      canvas.drawPath(
        trunk,
        Paint()
          ..color = const Color(0xFF8D6E63)
          ..strokeWidth = u * 0.22
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round,
      );
      // Lá dừa.
      final leaf = Paint()
        ..color = GameColors.grass
        ..strokeWidth = u * 0.16
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      for (var k = 0; k < 5; k++) {
        final a = -math.pi * 0.85 + k * math.pi * 0.22;
        canvas.drawLine(
            top, top + Offset(math.cos(a) * u * 0.9, math.sin(a) * u * 0.9), leaf);
      }
      // Trái dừa.
      canvas.drawCircle(top + Offset(0, u * 0.18), u * 0.14,
          Paint()..color = const Color(0xFF6D4C41));
    }
  }

  void _fishStall(Canvas canvas, Offset c, int level, double w) {
    final u = w * 0.05;
    if (level <= 0) {
      _ghost(canvas, c, u * 1.6);
      return;
    }
    final stallW = u * (1.8 + level * 0.3);
    final stallH = u * 1.1;
    final box = Rect.fromLTWH(c.dx - stallW / 2, c.dy, stallW, stallH);
    canvas.drawRect(box, Paint()..color = const Color(0xFFBCAAA4));
    // Mái sạp.
    final roof = Path()
      ..moveTo(box.left - u * 0.2, box.top)
      ..lineTo(c.dx, box.top - u * 0.55)
      ..lineTo(box.right + u * 0.2, box.top)
      ..close();
    canvas.drawPath(roof, Paint()..color = GameColors.accent);
    // Cá trên sạp.
    final fish = Paint()..color = GameColors.seaDeep;
    for (var i = 0; i < level + 1; i++) {
      final fx = box.left + stallW * (i + 0.5) / (level + 1);
      final fy = box.top + stallH * 0.45;
      canvas.drawOval(
          Rect.fromCenter(center: Offset(fx, fy), width: u * 0.55, height: u * 0.28),
          fish);
      final tail = Path()
        ..moveTo(fx + u * 0.26, fy)
        ..lineTo(fx + u * 0.45, fy - u * 0.14)
        ..lineTo(fx + u * 0.45, fy + u * 0.14)
        ..close();
      canvas.drawPath(tail, fish);
    }
    if (level >= 3) {
      // Cờ nhỏ trên mái.
      canvas.drawLine(Offset(c.dx, box.top - u * 0.55),
          Offset(c.dx, box.top - u * 1.05),
          Paint()
            ..color = GameColors.ink
            ..strokeWidth = 2);
      final flag = Path()
        ..moveTo(c.dx, box.top - u * 1.05)
        ..lineTo(c.dx + u * 0.5, box.top - u * 0.92)
        ..lineTo(c.dx, box.top - u * 0.8)
        ..close();
      canvas.drawPath(flag, Paint()..color = const Color(0xFFE53935));
    }
  }

  void _dolphinPlayground(Canvas canvas, Offset c, int level, double w) {
    final u = w * 0.05;
    if (level <= 0) {
      _ghost(canvas, c, u * 1.6);
      return;
    }
    // Hồ nước.
    canvas.drawOval(
      Rect.fromCenter(center: c, width: u * (3 + level * 0.5), height: u * 1.6),
      Paint()..color = GameColors.seaDeep.withOpacity(0.75),
    );
    // Cá heo nhảy (thân cong + đuôi).
    final dolphin = Paint()
      ..color = GameColors.seaLight
      ..strokeWidth = u * 0.3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;
    final body = Path()
      ..moveTo(c.dx - u * 0.8, c.dy + u * 0.1)
      ..quadraticBezierTo(c.dx, c.dy - u * 0.9, c.dx + u * 0.8, c.dy + u * 0.1);
    canvas.drawPath(body, dolphin);
    canvas.drawCircle(c + Offset(u * 0.55, -u * 0.45), u * 0.07,
        Paint()..color = GameColors.ink);
    if (level >= 2) {
      // Vòng tung hứng.
      canvas.drawCircle(c + Offset(0, -u * 1.1), u * 0.3,
          Paint()
            ..color = GameColors.accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = u * 0.1);
    }
    if (level >= 3) {
      // Cá heo thứ hai nhỏ hơn.
      final body2 = Path()
        ..moveTo(c.dx + u * 0.4, c.dy + u * 0.5)
        ..quadraticBezierTo(
            c.dx + u * 1.1, c.dy - u * 0.2, c.dx + u * 1.7, c.dy + u * 0.5);
      canvas.drawPath(body2, dolphin..strokeWidth = u * 0.22);
    }
  }

  @override
  bool shouldRepaint(covariant IslandHomePainter oldDelegate) =>
      oldDelegate.levels != levels;
}
