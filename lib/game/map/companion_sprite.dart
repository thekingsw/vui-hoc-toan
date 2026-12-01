// Bạn đồng hành đi theo thuyền trên bản đồ (F7 mục 7C.5):
// cá heo/rùa bơi cạnh thuyền, hải âu bay trên thuyền. Cấp 2 biết
// nhảy, cấp 3 biết hát (nốt nhạc bay lên). Không bao giờ đói/
// buồn/chết — chỉ có phần thưởng khi nâng cấp.

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../game_image.dart';
import '../mascot/emote_effects.dart';
import 'companion_logic.dart';

/// Sprite một bạn đồng hành. [faceRight] là hướng bạn cần quay
/// mặt; sprite tự lật ngang ảnh khi khác hướng gốc của bạn.
class CompanionSprite extends ConsumerStatefulWidget {
  const CompanionSprite({
    super.key,
    required this.companion,
    required this.level,
    this.width = 44,
    this.faceRight = false,
    this.animate = true,
  });

  final Companion companion;
  final int level;
  final double width;
  final bool faceRight;
  final bool animate;

  @override
  ConsumerState<CompanionSprite> createState() => _CompanionSpriteState();
}

class _CompanionSpriteState extends ConsumerState<CompanionSprite>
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
    final w = widget.width;
    final image = GameImage(
      // Ngoại hình theo cấp: cấp 2 phụ kiện, cấp 3 vương miện.
      assetPath: widget.companion.assetForLevel(widget.level),
      width: w,
      fallback: SizedBox(width: w, height: w * 0.6),
    );
    final flipped = widget.faceRight != widget.companion.facesRight
        ? Transform.scale(scaleX: -1, child: image)
        : image;

    if (!widget.animate) return flipped;
    final reduceEffects = ref.watch(reduceEffectsProvider);
    if (reduceEffects) return flipped;

    return AnimatedBuilder(
      animation: _ctrl,
      builder: (context, child) {
        final t = _ctrl.value * 60;
        var dy = companionBob(t, widget.companion.kind);
        if (companionCanJump(widget.level)) {
          // Nhảy vọt lên: bạn bơi nhảy khỏi mặt nước, bạn bay
          // nhào lên cao hơn.
          final jumpH = widget.companion.kind == CompanionKind.swim
              ? w * 0.55
              : w * 0.35;
          dy -= companionJumpHeight(t) * jumpH;
        }
        final singT = companionCanSing(widget.level)
            ? companionSingTime(t)
            : null;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            Transform.translate(offset: Offset(0, dy), child: child),
            if (singT != null)
              Positioned(
                left: -w * 0.2,
                top: -w * 0.75 + dy,
                child: MusicNotes(t: singT, size: w * 1.3),
              ),
          ],
        );
      },
      child: flipped,
    );
  }
}
