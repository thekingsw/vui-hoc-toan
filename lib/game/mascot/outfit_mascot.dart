import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../widgets/mascot.dart';
import 'emote_logic.dart';
import 'outfits.dart';

/// Linh vật mặc trang phục ảnh nguyên + hoạt hình (F8 mục 2–3).
/// Thay DressedMascot/MascotWithItems: không còn ghép lớp đồ.
class OutfitMascot extends ConsumerStatefulWidget {
  const OutfitMascot({
    super.key,
    required this.mood,
    this.size = 96,
    this.animate = true,
    this.outfitOverride,
  });

  final MascotMood mood;
  final double size;
  final bool animate;

  /// Trang phục ép dùng (xem trước trong cửa hàng); null = đang mặc.
  final Outfit? outfitOverride;

  @override
  ConsumerState<OutfitMascot> createState() => OutfitMascotState();
}

class OutfitMascotState extends ConsumerState<OutfitMascot>
    with TickerProviderStateMixin {
  late final AnimationController _idle;
  late final AnimationController _emoteCtrl;
  Emote? _emote;

  @override
  void initState() {
    super.initState();
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..repeat();
    _emoteCtrl = AnimationController(vsync: this);
  }

  @override
  void dispose() {
    _idle.dispose();
    _emoteCtrl.dispose();
    super.dispose();
  }

  /// Chạy hoạt cảnh của trang phục (hoặc [e] nếu chỉ định).
  void playEmote([Emote? e]) {
    if (!widget.animate) return;
    final outfit = widget.outfitOverride ?? _currentOutfit(ref);
    final emote = e ?? outfit.emote;
    _emote = emote;
    _emoteCtrl.duration =
        Duration(milliseconds: ((emoteDuration[emote] ?? 1) * 1000).round());
    _emoteCtrl.forward(from: 0);
  }

  Outfit _currentOutfit(WidgetRef ref) {
    final equipped = ref.read(equippedItemsProvider).valueOrNull ?? const {};
    final outfits = ref.read(outfitsProvider).valueOrNull ?? const [];
    for (final o in outfits) {
      if (equipped.contains(o.ownedId)) return o;
    }
    return noneOutfit;
  }

  @override
  Widget build(BuildContext context) {
    final reduceEffects = ref.watch(reduceEffectsProvider);
    final outfit = widget.outfitOverride ?? _currentOutfit(ref);
    final asset = outfit.assetFor(widget.mood);
    final size = widget.size;

    Widget image = Image.asset(
      asset,
      width: size * 1.3,
      height: size * 1.3,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) =>
          MascotWidget(mood: widget.mood, size: size),
    );

    if (widget.animate) {
      image = AnimatedBuilder(
        animation: Listenable.merge([_idle, _emoteCtrl]),
        builder: (context, child) {
          MascotPose pose;
          if (_emote != null && _emoteCtrl.isAnimating) {
            pose = reduceEffects
                ? idlePose(_idle.value * 60)
                : emotePose(_emote!, _emoteCtrl.value);
          } else {
            pose = idlePose(_idle.value * 60);
            if (reduceEffects) {
              pose = MascotPose(sy: 1 + (pose.sy - 1) * 0.5);
            }
          }
          return Transform.translate(
            offset: Offset(pose.dx * size, pose.dy * size),
            child: Transform.rotate(
              angle: pose.rot * math.pi / 180,
              child: Transform.scale(
                scaleX: pose.sx,
                scaleY: pose.sy,
                alignment: const Alignment(0, 0.86),
                child: child,
              ),
            ),
          );
        },
        child: image,
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: OverflowBox(
        maxWidth: size * 1.3,
        maxHeight: size * 1.3,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 120),
          child: KeyedSubtree(key: ValueKey(asset), child: image),
        ),
      ),
    );
  }
}

/// Danh mục trang phục (assets/config/outfits.json).
final outfitsProvider = FutureProvider<List<Outfit>>((ref) async {
  return loadOutfits();
});
