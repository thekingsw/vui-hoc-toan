import 'dart:math';

import 'package:flutter/material.dart';

import '../../providers/app_providers.dart';
import '../../theme/game_theme.dart';
import '../../widgets/mascot.dart';
import '../boss/boss_logic.dart';
import '../game_image.dart';
import '../mascot/emote_effects.dart';

/// Widget thuần cho F6 mini game (Sân chơi, Câu cá số, Đại bác, kết quả).
/// Tách riêng để test tràn layout ở nhiều cỡ màn (luật F0).

/// Nền gradient biển thường của Câu cá/Đại bác (khi không có nền
/// event, hoặc ảnh nền event chưa tải về).
class SeaGradientBackground extends StatelessWidget {
  const SeaGradientBackground({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [GameColors.seaLight, GameColors.seaDeep],
        ),
      ),
    );
  }
}

/// Thanh thời gian mảnh 6 dp (DESIGN F6.4): chạy từ seaLight sang accent
/// khi tính giờ bật. [fraction] = phần thời gian CÒN LẠI (1 -> 0).
class MiniTimerBar extends StatelessWidget {
  const MiniTimerBar({super.key, required this.fraction});

  final double fraction;

  @override
  Widget build(BuildContext context) {
    final f = fraction.clamp(0.0, 1.0);
    final color = Color.lerp(GameColors.accent, GameColors.seaLight, f)!;
    return SizedBox(
      height: 6,
      child: LinearProgressIndicator(
        value: f,
        minHeight: 6,
        backgroundColor: Colors.white.withOpacity(0.35),
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

/// Thẻ 1 trò trong màn Sân chơi (DESIGN F6.2): cao 160 dp, nền biển,
/// minh họa 96 dp, tên + mô tả + kỷ lục + nút «Chơi» 56 dp accent.
class MiniGameCard extends StatelessWidget {
  const MiniGameCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.recordText,
    required this.imageAsset,
    required this.onPlay,
  });

  final String title;
  final String subtitle;
  final String recordText;
  final String imageAsset;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 160,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [GameColors.seaLight, GameColors.seaDeep],
        ),
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(16),
      child: LayoutBuilder(
        builder: (context, constraints) {
          // Màn hẹp (<340 dp): minh họa nhỏ lại để cột chữ còn chỗ,
          // tránh tràn dọc do chữ xuống dòng nhiều (luật F0).
          final imageSize = constraints.maxWidth < 340 ? 64.0 : 96.0;
          return Row(
            children: [
              GameImage(
                assetPath: imageAsset,
                width: imageSize,
                height: imageSize,
                fallback: Icon(Icons.sports_esports,
                    size: imageSize, color: Colors.white),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontFamily: 'Baloo2',
                          fontWeight: FontWeight.w700,
                          fontSize: 24,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        subtitle,
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: Colors.white,
                        ),
                      ),
                    ),
                    const SizedBox(height: 4),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        recordText,
                        style: const TextStyle(
                          fontFamily: 'Nunito',
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: GameColors.sand,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: onPlay,
                  style: FilledButton.styleFrom(
                    backgroundColor: GameColors.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Chơi',
                    style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontWeight: FontWeight.w700,
                      fontSize: 18,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Một con cá mang số (DESIGN F6.3): ảnh deco_fish đổi màu bằng hue,
/// số Baloo2 28 sp trắng viền ink trên thân. [highlight] = viền accent
/// nhấp nháy gợi ý; [flashWrong] = nháy cam wrongSoft khi chạm sai.
class FishNumber extends StatelessWidget {
  const FishNumber({
    super.key,
    required this.label,
    required this.hueDegrees,
    this.size = 96,
    this.highlight = false,
    this.flashWrong = false,
  });

  final String label;
  final double hueDegrees;
  final double size;
  final bool highlight;
  final bool flashWrong;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size * 0.72,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ColorFiltered(
            colorFilter: ColorFilter.matrix(hueMatrix(hueDegrees)),
            child: GameImage(
              assetPath: 'assets/images/map/deco_fish.webp',
              width: size,
              height: size * 0.72,
              fallback: Icon(Icons.set_meal,
                  size: size * 0.7, color: GameColors.accent),
            ),
          ),
          if (flashWrong)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: GameColors.wrongSoft.withOpacity(0.35),
                  borderRadius: BorderRadius.circular(size * 0.36),
                ),
              ),
            ),
          if (highlight)
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(color: GameColors.accent, width: 3),
                  borderRadius: BorderRadius.circular(size * 0.36),
                ),
              ),
            ),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              style: TextStyle(
                fontFamily: 'Baloo2',
                fontWeight: FontWeight.w800,
                fontSize: 28,
                color: Colors.white,
                shadows: const [
                  Shadow(color: GameColors.ink, offset: Offset(1.5, 0)),
                  Shadow(color: GameColors.ink, offset: Offset(-1.5, 0)),
                  Shadow(color: GameColors.ink, offset: Offset(0, 1.5)),
                  Shadow(color: GameColors.ink, offset: Offset(0, -1.5)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Xô gỗ 96 dp (CustomPaint) ở đáy màn Câu cá số (DESIGN F6.3).
class BucketPainter extends CustomPainter {
  const BucketPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final wood = Paint()..color = const Color(0xFF8D6E63);
    final woodDark = Paint()..color = const Color(0xFF6D4C41);
    final band = Paint()..color = const Color(0xFF455A64);
    // Thân xô hình thang.
    final body = Path()
      ..moveTo(w * 0.08, h * 0.18)
      ..lineTo(w * 0.92, h * 0.18)
      ..lineTo(w * 0.82, h * 0.96)
      ..lineTo(w * 0.18, h * 0.96)
      ..close();
    canvas.drawPath(body, wood);
    // Ván dọc.
    for (var i = 1; i < 4; i++) {
      final x = w * (0.08 + 0.84 * i / 4);
      canvas.drawLine(
        Offset(x, h * 0.20),
        Offset(w * (0.18 + 0.64 * i / 4), h * 0.94),
        woodDark..strokeWidth = w * 0.015,
      );
    }
    // Hai đai sắt.
    canvas.drawRect(Rect.fromLTWH(w * 0.07, h * 0.30, w * 0.86, h * 0.07), band);
    canvas.drawRect(Rect.fromLTWH(w * 0.14, h * 0.72, w * 0.72, h * 0.07), band);
    // Miệng xô.
    canvas.drawOval(
      Rect.fromLTWH(w * 0.04, h * 0.08, w * 0.92, h * 0.16),
      woodDark,
    );
    canvas.drawOval(
      Rect.fromLTWH(w * 0.10, h * 0.11, w * 0.80, h * 0.10),
      Paint()..color = const Color(0xFF4E342E),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Một thùng gỗ mang đáp án (DESIGN F6.4): ảnh node_barrels 72 dp +
/// tấm biển đáp án Baloo2 22 sp dán trên thùng. [highlightCorrect] =
/// viền xanh correct quanh cả biển lẫn thùng + nền xanh nhạt khi hiện
/// đáp án đúng (phải thấy rõ từ xa).
class BarrelAnswer extends StatelessWidget {
  const BarrelAnswer({
    super.key,
    required this.label,
    this.size = 72,
    this.highlightCorrect = false,
  });

  final String label;
  final double size;
  final bool highlightCorrect;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size + 24,
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: highlightCorrect
          ? BoxDecoration(
              color: GameColors.correct.withOpacity(0.18),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: GameColors.correct, width: 3),
            )
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(
              color: GameColors.sand,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: highlightCorrect
                    ? GameColors.correct
                    : const Color(0xFF8D6E63),
                width: highlightCorrect ? 3 : 1.5,
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Baloo2',
                  fontWeight: FontWeight.w700,
                  fontSize: 22,
                  color: GameColors.ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: 2),
          GameImage(
            assetPath: 'assets/images/nodes/node_barrels.webp',
            width: size,
            height: size,
            fallback: Icon(Icons.inventory_2,
                size: size, color: const Color(0xFF8D6E63)),
          ),
        ],
      ),
    );
  }
}

/// Đại bác gỗ + sắt (CustomPaint) ở đáy màn Đại bác (DESIGN F6.4).
/// [angle] = góc nòng (radian, 0 = thẳng lên, âm = nghiêng trái).
class CannonPainter extends CustomPainter {
  const CannonPainter({required this.angle, this.recoil = 0});

  final double angle;

  /// Giật lùi 0..1 (nòng lùi xuống theo hướng ngược bắn).
  final double recoil;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final baseY = h * 0.92;
    final wood = Paint()..color = const Color(0xFF8D6E63);
    final iron = Paint()..color = const Color(0xFF37474F);
    final ironLight = Paint()..color = const Color(0xFF607D8B);

    // Bánh xe.
    canvas.drawCircle(Offset(cx - w * 0.22, baseY - h * 0.10), w * 0.13, wood);
    canvas.drawCircle(Offset(cx + w * 0.22, baseY - h * 0.10), w * 0.13, wood);
    canvas.drawCircle(Offset(cx - w * 0.22, baseY - h * 0.10), w * 0.05, iron);
    canvas.drawCircle(Offset(cx + w * 0.22, baseY - h * 0.10), w * 0.05, iron);
    // Bệ gỗ.
    final bed = Path()
      ..moveTo(cx - w * 0.34, baseY)
      ..lineTo(cx + w * 0.34, baseY)
      ..lineTo(cx + w * 0.20, baseY - h * 0.28)
      ..lineTo(cx - w * 0.20, baseY - h * 0.28)
      ..close();
    canvas.drawPath(bed, wood);

    // Nòng: xoay quanh trục ở giữa bệ.
    canvas.save();
    canvas.translate(cx, baseY - h * 0.30);
    canvas.rotate(angle);
    final back = recoil * h * 0.08;
    final barrel = RRect.fromRectAndRadius(
      Rect.fromLTWH(-w * 0.09, -h * 0.62 + back, w * 0.18, h * 0.62),
      Radius.circular(w * 0.06),
    );
    canvas.drawRRect(barrel, iron);
    // Vành miệng nòng + vành giữa.
    canvas.drawRect(
        Rect.fromLTWH(-w * 0.11, -h * 0.62 + back, w * 0.22, h * 0.09),
        ironLight);
    canvas.drawRect(
        Rect.fromLTWH(-w * 0.11, -h * 0.34 + back, w * 0.22, h * 0.07),
        ironLight);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant CannonPainter oldDelegate) =>
      oldDelegate.angle != angle || oldDelegate.recoil != recoil;
}

/// Phần thuần của màn kết quả mini game (DESIGN F6.5): linh vật 120 dp,
/// «Con trả lời đúng X/Y!», lời linh vật, xu nhận được, dải kỷ lục mới,
/// nút «Về sân chơi» (chơi xong là quay về màn mini game — người dùng
/// chốt bỏ nút «Chơi lại» ngày 30/11 sau khi test thật thấy bấm không
/// tác dụng).
class MiniResultView extends StatelessWidget {
  const MiniResultView({
    super.key,
    required this.correct,
    required this.total,
    required this.praise,
    required this.coinsEarned,
    required this.isNewRecord,
    required this.onBack,
    this.timedOutMessage,
    this.extraMessage,
  });

  final int correct;
  final int total;
  final String praise;
  final int coinsEarned;
  final bool isNewRecord;
  final VoidCallback onBack;

  /// Dòng «Hết giờ rồi, con làm được X câu!» khi lượt dừng vì hết giờ.
  final String? timedOutMessage;

  /// Dòng nhắn nhẹ thêm dưới lời khen (vd báo lên bậc khó của
  /// Châu rơi Noel). Null = không hiện.
  final String? extraMessage;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const MascotWidget(mood: MascotMood.happy, size: 120),
          const SizedBox(height: 12),
          if (timedOutMessage != null) ...[
            Text(
              timedOutMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Baloo2',
                fontWeight: FontWeight.w700,
                fontSize: 22,
                color: GameColors.ink,
              ),
            ),
            const SizedBox(height: 8),
          ],
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Con trả lời đúng $correct/$total!',
              style: const TextStyle(
                fontFamily: 'Baloo2',
                fontWeight: FontWeight.w800,
                fontSize: 30,
                color: GameColors.ink,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            praise,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w700,
              fontSize: 18,
              color: GameColors.ink,
            ),
          ),
          if (extraMessage != null) ...[
            const SizedBox(height: 8),
            Text(
              extraMessage!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w700,
                fontSize: 16,
                color: GameColors.seaDeep,
              ),
            ),
          ],
          if (isNewRecord) ...[
            const SizedBox(height: 12),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFC107),
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Text(
                'Kỷ lục mới!',
                style: TextStyle(
                  fontFamily: 'Baloo2',
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                  color: GameColors.ink,
                ),
              ),
            ),
          ],
          if (coinsEarned > 0) ...[
            const SizedBox(height: 12),
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.monetization_on,
                    color: GameColors.accent, size: 28),
                const SizedBox(width: 6),
                Text(
                  '+$coinsEarned xu',
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontWeight: FontWeight.w800,
                    fontSize: 22,
                    color: GameColors.accent,
                  ),
                ),
              ],
            ),
          ],
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            height: 56,
            child: FilledButton(
              onPressed: onBack,
              style: FilledButton.styleFrom(
                backgroundColor: GameColors.accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: const Text(
                'Về sân chơi',
                style: TextStyle(
                  fontFamily: 'Baloo2',
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Vẽ 3 ngôi sao vọt lên khi hết vòng Câu cá số (DESIGN F6.3).
class StarBurstPainter extends CustomPainter {
  const StarBurstPainter({required this.t});

  /// Tiến trình 0..1.
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = GameColors.accent;
    final cx = size.width / 2;
    final cy = size.height;
    for (var i = 0; i < 3; i++) {
      final dx = (i - 1) * size.width * 0.22;
      final rise = sin(t * pi) * size.height * 0.7;
      _star(canvas, Offset(cx + dx, cy - rise), size.width * 0.10, paint);
    }
  }

  void _star(Canvas canvas, Offset c, double r, Paint paint) {
    final path = Path();
    for (var i = 0; i < 10; i++) {
      final rad = i.isEven ? r : r * 0.45;
      final a = -pi / 2 + i * pi / 5;
      final p = Offset(c.dx + rad * cos(a), c.dy + rad * sin(a));
      if (i == 0) {
        path.moveTo(p.dx, p.dy);
      } else {
        path.lineTo(p.dx, p.dy);
      }
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant StarBurstPainter oldDelegate) =>
      oldDelegate.t != t;
}

/// Pháo hoa nổ khi đạn đại bác trúng thùng (F6.4, sửa 30/11 theo test
/// thật: hiệu ứng cũ chỉ là mấy mảnh gỗ nhỏ 400 ms nên không thấy).
/// Tia lửa + sao ✦ + chấm tròn bắn mọi hướng từ tâm, rơi nhẹ theo
/// trọng lực, mờ dần. [u] ∈ [0,1] tương ứng ~600 ms. Vẽ tràn khung
/// (nơi gọi dùng Stack clipBehavior: Clip.none).
class FireworkBurst extends StatelessWidget {
  const FireworkBurst({super.key, required this.u, required this.size});

  final double u;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (u <= 0 || u >= 1) return const SizedBox.shrink();
    return IgnorePointer(
      child: CustomPaint(
        size: Size(size, size),
        painter: _FireworkPainter(u),
      ),
    );
  }
}

class _FireworkPainter extends CustomPainter {
  _FireworkPainter(this.u);

  final double u;

  static const _colors = [
    GameColors.accent,
    GameColors.sand,
    Colors.white,
    GameColors.correct,
  ];

  @override
  void paint(Canvas canvas, Size s) {
    final center = Offset(s.width / 2, s.height / 2);
    final fade = (1 - u).clamp(0.0, 1.0);
    // Tia lửa: đoạn thẳng từ gần tâm bắn ra ngoài, dài dần rồi mờ.
    final rayPaint = Paint()
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 14; i++) {
      final a = i * 2 * pi / 14 + 0.2;
      final r0 = s.width * (0.06 + 0.30 * u);
      final r1 = s.width * (0.18 + 0.34 * u);
      rayPaint.color = _colors[i % _colors.length].withOpacity(fade);
      canvas.drawLine(
        Offset(center.dx + r0 * cos(a), center.dy + r0 * sin(a)),
        Offset(center.dx + r1 * cos(a), center.dy + r1 * sin(a)),
        rayPaint,
      );
    }
    // Sao ✦ bay ra kèm rơi nhẹ.
    for (var i = 0; i < 8; i++) {
      final a = i * pi / 4 + 0.45;
      final d = s.width * (0.10 + 0.36 * u);
      final p = Offset(
        center.dx + d * cos(a),
        center.dy + d * sin(a) + s.height * 0.10 * u * u,
      );
      final paint = Paint()
        ..color = _colors[(i + 1) % _colors.length].withOpacity(fade);
      drawSparkle(canvas, p, s.width * 0.055 * (1 - 0.4 * u), paint);
    }
    // Chấm tròn rơi theo trọng lực.
    for (var i = 0; i < 10; i++) {
      final a = i * 2 * pi / 10 + 0.9;
      final d = s.width * (0.08 + 0.30 * u);
      final p = Offset(
        center.dx + d * cos(a),
        center.dy + d * sin(a) + s.height * 0.16 * u * u,
      );
      canvas.drawCircle(
        p,
        s.width * 0.022,
        Paint()
          ..color = _colors[(i + 2) % _colors.length].withOpacity(fade),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _FireworkPainter oldDelegate) =>
      oldDelegate.u != u;
}
