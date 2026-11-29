import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../services/haptic_service.dart';
import '../../widgets/mascot.dart';
import 'emote_logic.dart';
import 'mascot_controller.dart';
import 'outfits.dart';

/// Linh vật mặc trang phục ảnh nguyên + hoạt hình (F8 mục 2–3).
/// Thay DressedMascot/MascotWithItems: không còn ghép lớp đồ.
class OutfitMascot extends ConsumerStatefulWidget {
  const OutfitMascot({
    super.key,
    required this.mood,
    this.size = 96,
    this.animate = true,
    this.outfit,
    this.controller,
  });

  final MascotMood mood;
  final double size;
  final bool animate;

  /// Trang phục ép dùng (xem trước trong cửa hàng); null = đang mặc.
  final Outfit? outfit;

  /// Điều khiển trạng thái từ bên ngoài (F9 mục 2.3).
  final MascotController? controller;

  @override
  ConsumerState<OutfitMascot> createState() => OutfitMascotState();
}

class OutfitMascotState extends ConsumerState<OutfitMascot>
    with TickerProviderStateMixin {
  late final AnimationController _idle;
  late final AnimationController _emoteCtrl;
  late final AnimationController _changeCtrl;
  Emote? _emote;
  Outfit? _shownOutfit;
  Outfit? _pendingOutfit;
  Timer? _tryTimer;
  final _rng = math.Random();

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onController);
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..repeat();
    _emoteCtrl = AnimationController(vsync: this);
    _changeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          // Sau khi thay đồ xong: chạy hoạt cảnh của trang phục.
          final o = _shownOutfit;
          if (o != null) playEmote(o.emote);
        }
      });
    _changeCtrl.addListener(() {
      // Đổi ảnh đúng lúc chớp cao nhất (~300 ms).
      if (_pendingOutfit != null && _changeCtrl.value >= 0.5) {
        setState(() {
          _shownOutfit = _pendingOutfit;
          _pendingOutfit = null;
        });
      }
    });
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_onController);
    _tryTimer?.cancel();
    _idle.dispose();
    _emoteCtrl.dispose();
    _changeCtrl.dispose();
    super.dispose();
  }

  void _onController() {
    final c = widget.controller;
    if (c == null || !mounted) return;
    switch (c.state) {
      case MascotState.tryOn:
        if (c.outfit != null) changeOutfit(c.outfit!, tryOnly: true);
      case MascotState.bought:
        if (c.outfit != null) changeOutfit(c.outfit!);
      case MascotState.cheer:
        playEmote(Emote.cheer);
      case MascotState.cool:
        playEmote(Emote.cool);
      case MascotState.spin:
        playEmote(Emote.spin);
      default:
        break;
    }
  }

  /// Chạy hoạt cảnh của trang phục (hoặc [e] nếu chỉ định).
  void playEmote([Emote? e]) {
    if (!widget.animate) return;
    final outfit = _shownOutfit ?? widget.outfit ?? _currentOutfit(ref);
    final emote = e ?? outfit.emote;
    _emote = emote;
    _emoteCtrl.duration =
        Duration(milliseconds: ((emoteDuration[emote] ?? 1) * 1000).round());
    _emoteCtrl.forward(from: 0);
    // Âm/rung theo F8 mục 3.3.
    final sound = ref.read(soundServiceProvider);
    final haptics = ref.read(hapticServiceProvider);
    switch (emote) {
      case Emote.cheer:
        sound.playStar();
        haptics.fire(HapticEvent.combo);
      case Emote.cool:
        sound.playStar();
        haptics.fire(HapticEvent.tap);
      case Emote.spin:
        sound.playCombo();
        haptics.fire(HapticEvent.combo);
    }
  }

  /// Hoạt cảnh ngẫu nhiên (chạm vào linh vật trong cửa hàng).
  void playRandomEmote() {
    playEmote(Emote.values[_rng.nextInt(Emote.values.length)]);
  }

  /// Chuỗi thay trang phục (F8 mục 3.4): ép → bật lên → chớp trắng
  /// đổi ảnh → hạ cánh → hoạt cảnh của bộ. [tryOnly]: mặc thử —
  /// chỉ 0–600 ms, sau 3 giây tự chạy hoạt cảnh một lần.
  void changeOutfit(Outfit outfit, {bool tryOnly = false}) {
    if (!widget.animate) {
      setState(() => _shownOutfit = outfit);
      return;
    }
    _tryTimer?.cancel();
    _pendingOutfit = outfit;
    ref.read(hapticServiceProvider).fire(HapticEvent.tap);
    _changeCtrl.forward(from: 0);
    if (tryOnly) {
      _tryTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) playEmote(outfit.emote);
      });
    }
  }

  Outfit _currentOutfit(WidgetRef ref) {
    final equipped = ref.read(equippedItemsProvider).valueOrNull ?? const {};
    final outfits = ref.read(outfitsProvider).valueOrNull ?? const [];
    for (final o in outfits) {
      if (equipped.contains(o.ownedId)) return o;
    }
    return noneOutfit;
  }

  /// Tư thế chuỗi thay đồ theo u ∈ [0,1] (600 ms).
  MascotPose _changePose(double u) {
    if (u < 0.25) {
      // Ép: sy 0,88, sx 1,08.
      final k = u / 0.25;
      return MascotPose(sy: 1 - 0.12 * k, sx: 1 + 0.08 * k);
    }
    if (u < 0.58) {
      // Bật lên: dy −0,18, sy 1,12.
      final k = (u - 0.25) / 0.33;
      return MascotPose(dy: -0.18 * math.sin(k * math.pi), sy: 1.12, sx: 0.94);
    }
    // Hạ cánh ép sy 0,9 rồi bật lại.
    final k = (u - 0.58) / 0.42;
    final sy = k < 0.5 ? 1.12 - 0.22 * (k * 2) : 0.9 + 0.1 * ((k - 0.5) * 2);
    return MascotPose(sy: sy, sx: 1 + 0.5 * (1 - sy));
  }

  @override
  Widget build(BuildContext context) {
    final reduceEffects = ref.watch(reduceEffectsProvider);
    final outfit =
        _shownOutfit ?? widget.outfit ?? _currentOutfit(ref);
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
        animation: Listenable.merge([_idle, _emoteCtrl, _changeCtrl]),
        builder: (context, child) {
          MascotPose pose;
          if (_changeCtrl.isAnimating) {
            pose = reduceEffects
                ? idlePose(_idle.value * 60)
                : _changePose(_changeCtrl.value);
          } else if (_emote != null && _emoteCtrl.isAnimating) {
            pose = reduceEffects
                ? idlePose(_idle.value * 60)
                : emotePose(_emote!, _emoteCtrl.value);
          } else {
            pose = idlePose(_idle.value * 60);
            if (reduceEffects) {
              pose = MascotPose(sy: 1 + (pose.sy - 1) * 0.5);
            }
          }
          // Chớp trắng quanh mốc đổi ảnh (300 ms trong 600 ms).
          double flash = 0;
          if (_changeCtrl.isAnimating && !reduceEffects) {
            final u = _changeCtrl.value;
            flash = (1 - (u - 0.5).abs() / 0.15).clamp(0.0, 1.0) * 0.9;
          }
          return Transform.translate(
            offset: Offset(pose.dx * size, pose.dy * size),
            child: Transform.rotate(
              angle: pose.rot * math.pi / 180,
              child: Transform.scale(
                scaleX: pose.sx,
                scaleY: pose.sy,
                alignment: const Alignment(0, 0.86),
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    child!,
                    if (flash > 0)
                      Container(
                        width: size * 1.3,
                        height: size * 1.3,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(flash),
                          shape: BoxShape.circle,
                        ),
                      ),
                  ],
                ),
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
