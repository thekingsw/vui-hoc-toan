import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../theme/game_theme.dart';
import '../game_image.dart';
import '../mascot/mascot_controller.dart';
import '../mascot/outfit_mascot.dart';
import '../mascot/outfits.dart';
import '../shop/shop_items.dart';

/// Cảnh «linh vật trên thuyền» (F8 mục 4): thuyền → linh vật →
/// vẽ lại thân thuyền đè lên, linh vật trông như đứng trong thuyền.
class BoatScene extends ConsumerStatefulWidget {
  const BoatScene({
    super.key,
    required this.boat,
    required this.size,
    required this.outfit,
    this.mood = MascotMood.neutral,
    this.animate = true,
    this.controller,
  });

  final ShopItem boat;
  final double size;

  /// Trang phục linh vật mặc trên thuyền (F9 mục 2.3 — không tự đọc
  /// đồ đang mặc nữa).
  final Outfit outfit;
  final MascotMood mood;
  final bool animate;
  final MascotController? controller;

  @override
  ConsumerState<BoatScene> createState() => _BoatSceneState();
}

class _BoatSceneState extends ConsumerState<BoatScene>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    );
    if (widget.animate) _ctrl.repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final b = widget.size;
    final boat = widget.boat;
    final mascotW = b * boat.rideK;
    final canvas = mascotW * 1.3;
    final top = b * boat.rideFeet - 0.8308 * canvas;
    final left = b * boat.rideCx - canvas / 2;

    Widget scene = SizedBox(
      width: b,
      height: b,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          GameImage(assetPath: boat.asset, width: b, height: b, fallback: SizedBox(width: b, height: b)),
          Positioned(
            left: left,
            top: top,
            child: OutfitMascot(
              mood: widget.mood,
              size: mascotW,
              outfit: widget.outfit,
              controller: widget.controller,
            ),
          ),
          // Vẽ lại thân thuyền từ hullY trở xuống đè lên linh vật:
          // vùng đáy cao (1−hullY)×b, ảnh thuyền tràn lên trên bị cắt.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            height: (1 - boat.rideHullY) * b,
            child: ClipRect(
              child: OverflowBox(
                maxWidth: b,
                maxHeight: b,
                alignment: Alignment.bottomCenter,
                child: GameImage(assetPath: boat.asset, width: b, height: b, fallback: SizedBox(width: b, height: b)),
              ),
            ),
          ),
        ],
      ),
    );

    if (!widget.animate) return scene;
    final reduceEffects = ref.watch(reduceEffectsProvider);
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        if (reduceEffects) return child!;
        final t = _ctrl.value * 60;
        final dy = 0.012 * b * math.sin(2 * math.pi * t / 2.4);
        final rot = 1.5 * math.sin(2 * math.pi * t / 2.4 + 0.6);
        return Transform.translate(
          offset: Offset(0, dy),
          child: Transform.rotate(
            angle: rot * math.pi / 180,
            child: child,
          ),
        );
      },
      child: scene,
    );
  }
}

/// Cờ cắm trên đảo đã chinh phục (F8 mục 5). Chưa mua cờ thì vẽ
/// cờ mặc định bằng code.
class IslandFlag extends StatefulWidget {
  const IslandFlag({
    super.key,
    required this.size,
    this.flagAsset,
    this.phase = 0,
    this.animate = true,
  });

  final double size;
  final String? flagAsset;
  final double phase;
  final bool animate;

  @override
  State<IslandFlag> createState() => _IslandFlagState();
}

class _IslandFlagState extends State<IslandFlag>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    );
    if (widget.animate) _ctrl.repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final flag = widget.flagAsset != null
        ? GameImage(
            assetPath: widget.flagAsset!,
            width: widget.size,
            height: widget.size,
            fallback: CustomPaint(
              size: Size(widget.size, widget.size),
              painter: _DefaultFlagPainter(),
            ),
          )
        : CustomPaint(
            size: Size(widget.size, widget.size),
            painter: _DefaultFlagPainter(),
          );
    if (!widget.animate) return flag;
    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = _ctrl.value * 60 + widget.phase;
        final skew = 0.08 * math.sin(2 * math.pi * t / 1.6);
        return Transform(
          transform: Matrix4.skewX(skew),
          alignment: Alignment.bottomLeft,
          child: child,
        );
      },
      child: flag,
    );
  }
}

class _DefaultFlagPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final pole = Paint()
      ..color = const Color(0xFF5D4037)
      ..strokeWidth = w * 0.08
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(w * 0.15, h * 0.05), Offset(w * 0.15, h), pole);
    final flagPath = Path()
      ..moveTo(w * 0.15, h * 0.08)
      ..lineTo(w * 0.95, h * 0.3)
      ..lineTo(w * 0.15, h * 0.52)
      ..close();
    canvas.drawPath(flagPath, Paint()..color = GameColors.seaDeep);
  }

  @override
  bool shouldRepaint(_DefaultFlagPainter old) => false;
}
