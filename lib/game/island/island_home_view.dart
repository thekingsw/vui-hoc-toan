// Tranh đảo nhà bằng ảnh AI (thay IslandHomePainter vẽ bằng code):
// nền island_home.webp + 5 ảnh công trình đặt theo vị trí cố định
// trên đảo. Cấp 0 = bóng mờ gợi ý chỗ xây, cấp 1 = ảnh rõ,
// cấp 2 = to hơn một chút, cấp 3 = thêm quầng sáng + sao lấp lánh
// (bỏ lấp lánh khi giảm hiệu ứng).

import 'package:flutter/material.dart';

import '../../theme/game_theme.dart';
import '../game_image.dart';
import '../mascot/emote_effects.dart';

/// Vị trí + cỡ của một công trình, tính theo tỉ lệ khung ảnh đảo
/// (512×276): tâm ngang [cx], đáy [bottomY], bề rộng [widthFrac];
/// [aspect] = chiều cao / chiều rộng của file ảnh công trình.
class _Spot {
  const _Spot(this.id, this.cx, this.bottomY, this.widthFrac, this.aspect);

  final String id;
  final double cx;
  final double bottomY;
  final double widthFrac;
  final double aspect;
}

// Vẽ từ xa (đáy cao) tới gần (đáy thấp) để công trình gần che xa.
const _spots = <_Spot>[
  _Spot('coconut_garden', 0.79, 0.55, 0.20, 488 / 512),
  _Spot('lighthouse', 0.185, 0.60, 0.11, 512 / 277),
  _Spot('fish_stall', 0.66, 0.78, 0.17, 512 / 433),
  _Spot('dolphin_playground', 0.32, 0.85, 0.19, 512 / 469),
  _Spot('pier', 0.47, 0.95, 0.28, 346 / 512),
];

/// Tranh đảo nhà: [levels] là cấp của từng công trình
/// (0 = chưa xây). Tự căn khung đúng tỉ lệ ảnh nền 512:276,
/// vừa trong vùng được cấp và căn giữa.
class IslandHomeView extends StatelessWidget {
  const IslandHomeView({
    super.key,
    required this.levels,
    this.reduceEffects = false,
  });

  final Map<String, int> levels;
  final bool reduceEffects;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW =
            constraints.maxWidth.isFinite ? constraints.maxWidth : 380.0;
        final maxH = constraints.maxHeight.isFinite
            ? constraints.maxHeight
            : maxW * 276 / 512;
        var w = maxW;
        var h = w * 276 / 512;
        if (h > maxH) {
          h = maxH;
          w = h * 512 / 276;
        }
        return Center(
          child: SizedBox(
            width: w,
            height: h,
            child: Stack(
              fit: StackFit.expand,
              clipBehavior: Clip.none,
              children: [
                GameImage(
                  assetPath: 'assets/images/island_build/island_home.webp',
                  fit: BoxFit.cover,
                  fallback: Container(color: GameColors.seaLight),
                ),
                for (final spot in _spots) ..._building(spot, w, h),
              ],
            ),
          ),
        );
      },
    );
  }

  List<Widget> _building(_Spot s, double w, double h) {
    final level = levels[s.id] ?? 0;
    final scale = level >= 3 ? 1.24 : (level == 2 ? 1.12 : 1.0);
    final bw = w * s.widthFrac * scale;
    final bh = bw * s.aspect;
    final left = w * s.cx - bw / 2;
    final bottom = h * (1 - s.bottomY);
    final centerY = h * s.bottomY - bh / 2;
    final img = GameImage(
      assetPath: 'assets/images/island_build/building_${s.id}.webp',
      width: bw,
      fallback: _fallback(bw),
    );
    return [
      // Quầng sáng + sao lấp lánh cho cấp 3 (sau ảnh công trình).
      if (level >= 3 && !reduceEffects) ...[
        Positioned(
          left: w * s.cx - bw * 0.75,
          top: centerY - bw * 0.75,
          width: bw * 1.5,
          height: bw * 1.5,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: RadialGradient(
                colors: [
                  GameColors.sand.withOpacity(0.55),
                  GameColors.sand.withOpacity(0.0),
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: w * s.cx - bw * 0.75,
          top: centerY - bw * 0.75,
          width: bw * 1.5,
          height: bw * 1.5,
          child: IgnorePointer(
            child: CustomPaint(painter: _SparklePainter()),
          ),
        ),
      ],
      // Vòng gợi ý chỗ xây khi chưa có công trình.
      if (level <= 0)
        Positioned(
          left: w * s.cx - bw * 0.4,
          top: h * s.bottomY - bw * 0.4,
          width: bw * 0.8,
          height: bw * 0.8,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: Colors.white.withOpacity(0.25),
              border: Border.all(
                color: GameColors.mystery.withOpacity(0.7),
                width: 2,
              ),
            ),
          ),
        ),
      Positioned(
        left: left,
        bottom: bottom,
        width: bw,
        child: level <= 0 ? Opacity(opacity: 0.25, child: img) : img,
      ),
    ];
  }

  Widget _fallback(double bw) {
    return Container(
      width: bw,
      height: bw * 0.8,
      decoration: const BoxDecoration(
        color: GameColors.fog,
        shape: BoxShape.circle,
      ),
      child: Icon(Icons.home, color: GameColors.mystery, size: bw * 0.4),
    );
  }
}

/// Bốn ngôi sao ✦ tĩnh quanh công trình cấp 3.
class _SparklePainter extends CustomPainter {
  static const _spots = [
    Offset(0.16, 0.20),
    Offset(0.84, 0.16),
    Offset(0.72, 0.64),
    Offset(0.26, 0.72),
  ];
  static const _colors = [
    GameColors.accent,
    Colors.white,
    GameColors.sand,
    GameColors.accent,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < _spots.length; i++) {
      drawSparkle(
        canvas,
        Offset(_spots[i].dx * size.width, _spots[i].dy * size.height),
        size.width * 0.07,
        Paint()..color = _colors[i].withOpacity(0.9),
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
