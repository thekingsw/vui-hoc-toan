import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../services/haptic_service.dart';
import '../../theme/game_theme.dart';
import '../../widgets/mascot.dart';
import '../effects/confetti_burst.dart';
import '../game_image.dart';
import '../shop/shop_items.dart';
import 'emote_effects.dart';
import 'emote_logic.dart';
import 'mascot_anchors.dart';
import 'mascot_controller.dart';
import 'mascot_state_logic.dart';
import 'outfits.dart';

/// Linh vật mặc trang phục ảnh nguyên + máy trạng thái (F8 mục 2–3,
/// F9 mục 3). Dáng ảnh và chuyển động lấy từ hàm thuần
/// `spriteAt`/`motionAt`; widget chỉ chạy đồng hồ và vẽ.
class OutfitMascot extends ConsumerStatefulWidget {
  const OutfitMascot({
    super.key,
    required this.mood,
    this.size = 96,
    this.animate = true,
    this.outfit,
    this.controller,
    this.accessories,
  });

  final MascotMood mood;
  final double size;
  final bool animate;

  /// Trang phục ép dùng (xem trước trong cửa hàng); null = đang mặc.
  final Outfit? outfit;

  /// Điều khiển trạng thái từ bên ngoài (F9 mục 2.3).
  final MascotController? controller;

  /// Phụ kiện ép dùng (xem trước trong cửa hàng); null = phụ kiện
  /// bé đang trang bị thật. Mọi nơi vẽ cáo đều qua đây nên mũ đã
  /// mua hiện nhất quán ở sân khấu, bản đồ, đảo, kết quả.
  final List<ShopItem>? accessories;

  @override
  ConsumerState<OutfitMascot> createState() => OutfitMascotState();
}

class OutfitMascotState extends ConsumerState<OutfitMascot>
    with TickerProviderStateMixin {
  late final AnimationController _idle;
  late final AnimationController _stateCtrl;
  late final AnimationController _changeCtrl;
  late final AnimationController _trickCtrl;
  MascotState? _state;
  String? _bubbleText;
  bool _confettiFired = false;
  int _confettiKey = 0;
  IdleTrick? _trick;
  IdleTrick? _lastTrick;
  Outfit? _shownOutfit;
  Outfit? _pendingOutfit;
  bool _changeTryOnly = false;
  Timer? _tryTimer;
  Timer? _trickTimer;
  final _rng = math.Random();

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_onController);
    _idle = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..repeat();
    _stateCtrl = AnimationController(vsync: this)
      ..addListener(() {
        // cheer: pháo giấy bắn ở lần nhảy thứ hai (u ≈ 0,5).
        if (_state == MascotState.cheer &&
            !_confettiFired &&
            _stateCtrl.value >= 0.5) {
          _confettiFired = true;
          _confettiKey++;
          if (mounted) setState(() {});
        }
      })
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          final done = _state;
          _state = null;
          // bought: hoạt cảnh xong thì giữ happy 0,8 s.
          if (done == MascotState.cheer ||
              done == MascotState.cool ||
              done == MascotState.spin) {
            if (_afterEmoteHappy) {
              _afterEmoteHappy = false;
              _runState(MascotState.bought,
                  from: 0.6 / stateDuration(MascotState.bought));
              return;
            }
          }
          _scheduleTrick();
        }
      });
    _trickCtrl = AnimationController(vsync: this)
      ..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          _trick = null;
          _scheduleTrick();
        }
      });
    _changeCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed) {
          final o = _shownOutfit;
          if (o == null) return;
          if (_changeTryOnly) {
            // Mặc thử: happy 1 s kèm nhảy nhỏ (phần đuôi của tryOn).
            _runState(MascotState.tryOn,
                from: 0.6 / stateDuration(MascotState.tryOn));
          } else {
            // Mua xong: hoạt cảnh của bộ, rồi giữ happy 0,8 s.
            _afterEmoteHappy = true;
            playEmote(o.emote);
          }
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
    _scheduleTrick();
  }

  bool _afterEmoteHappy = false;

  @override
  void dispose() {
    widget.controller?.removeListener(_onController);
    _tryTimer?.cancel();
    _trickTimer?.cancel();
    _idle.dispose();
    _stateCtrl.dispose();
    _trickCtrl.dispose();
    _changeCtrl.dispose();
    super.dispose();
  }

  bool get _busy =>
      _stateCtrl.isAnimating || _changeCtrl.isAnimating || _trick != null;

  void _scheduleTrick() {
    _trickTimer?.cancel();
    if (!widget.animate) return;
    _trickTimer = Timer(Duration(milliseconds: 6000 + _rng.nextInt(3000)), () {
      if (!mounted) return;
      if (_busy) {
        _scheduleTrick();
        return;
      }
      final options =
          IdleTrick.values.where((t) => t != _lastTrick).toList();
      final trick = options[_rng.nextInt(options.length)];
      _lastTrick = trick;
      _trick = trick;
      _trickCtrl.duration =
          Duration(milliseconds: (trickDuration(trick) * 1000).round());
      _trickCtrl.forward(from: 0);
    });
  }

  void _runState(MascotState s, {double from = 0, String? bubbleText}) {
    if (!widget.animate) return;
    _trickTimer?.cancel();
    _trick = null;
    _trickCtrl.stop();
    _state = s;
    _bubbleText = bubbleText;
    _confettiFired = false;
    _stateCtrl.duration =
        Duration(milliseconds: (stateDuration(s) * 1000).round());
    _stateCtrl.forward(from: from);
  }

  void _onController() {
    final c = widget.controller;
    if (c == null || !mounted) return;
    _handleState(c.state, outfit: c.outfit, bubbleText: c.bubbleText);
  }

  void _handleState(MascotState state,
      {Outfit? outfit, String? bubbleText}) {
    switch (state) {
      case MascotState.tryOn:
        if (outfit != null) changeOutfit(outfit, tryOnly: true);
      case MascotState.bought:
        if (outfit != null) changeOutfit(outfit);
      case MascotState.cheer:
        playEmote(Emote.cheer);
      case MascotState.cool:
        playEmote(Emote.cool);
      case MascotState.spin:
        playEmote(Emote.spin);
      case MascotState.browse:
      case MascotState.cantAfford:
      case MascotState.dance:
      case MascotState.comfort:
      case MascotState.happyHop:
      case MascotState.thinkHold:
        _runState(state, bubbleText: bubbleText);
      case MascotState.idle:
        break;
    }
  }

  /// Chạy hoạt cảnh của trang phục (hoặc [e] nếu chỉ định).
  void playEmote([Emote? e]) {
    if (!widget.animate) return;
    final outfit = _shownOutfit ?? widget.outfit ?? _currentOutfit(ref);
    final emote = e ?? outfit.emote;
    _runState(switch (emote) {
      Emote.cheer => MascotState.cheer,
      Emote.cool => MascotState.cool,
      Emote.spin => MascotState.spin,
      Emote.dance => MascotState.dance,
    });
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
      case Emote.dance:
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
    _changeTryOnly = tryOnly;
    _pendingOutfit = outfit;
    ref.read(hapticServiceProvider).fire(HapticEvent.tap);
    _changeCtrl.forward(from: 0);
    if (tryOnly) {
      _tryTimer = Timer(const Duration(seconds: 3), () {
        if (mounted) playEmote(outfit.emote);
      });
    }
  }

  List<ShopItem> _equippedAccessories(WidgetRef ref) {
    final equipped = ref.watch(equippedItemsProvider).valueOrNull ?? const {};
    final items = ref.watch(shopItemsProvider).valueOrNull ?? const [];
    return [
      for (final i in items)
        if (i.isMascotItem && equipped.contains(i.id)) i,
    ];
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

  /// Hiệu ứng theo trạng thái đang chạy (F9 mục 3.4).
  List<Widget> _effects(double size, double stateT, double stateU) {
    final out = <Widget>[];
    // Vòng sao lúc thay đồ (300–800 ms của chuỗi 600 ms → u 0,5–1
    // của changeCtrl, kéo dài thêm một nhịp sau khi hạ cánh).
    if (_changeCtrl.isAnimating && _changeCtrl.value > 0.5) {
      out.add(StarRing(u: (_changeCtrl.value - 0.5) * 2, size: size * 1.3));
    }
    switch (_state) {
      case MascotState.cheer:
        if (_confettiFired) {
          out.add(Positioned.fill(
            child: ConfettiBurst(key: ValueKey(_confettiKey)),
          ));
        }
      case MascotState.cool:
        out.add(SparkleStars(u: stateU, size: size));
      case MascotState.spin:
        if (stateU > 0.7) {
          out.add(StarRing(u: (stateU - 0.7) / 0.3, size: size * 1.3));
        }
      case MascotState.dance:
        out.add(MusicNotes(t: stateT, size: size));
      case MascotState.browse:
        out.add(ThoughtDots(t: stateT, size: size));
      case MascotState.bought:
        out.add(StarRing(u: stateU, size: size * 1.3));
      default:
        break;
    }
    return out;
  }

  MascotMood get _spriteMood {
    if (_trick != null && _trickCtrl.isAnimating) {
      return trickSprite(_trick!);
    }
    final s = _state;
    if (s != null && (_stateCtrl.isAnimating || _stateCtrl.value > 0)) {
      return spriteAt(s, _stateCtrl.value * stateDuration(s));
    }
    return widget.mood;
  }

  @override
  Widget build(BuildContext context) {
    // Phản ứng theo sự kiện game (F9 mục 3.3).
    ref.listen<MascotReaction?>(mascotReactionProvider, (prev, next) {
      if (next == null || !widget.animate) return;
      if (prev != null && prev.seq == next.seq) return;
      _handleState(next.state,
          outfit: next.outfit, bubbleText: next.bubbleText);
    });
    final reduceEffects = ref.watch(reduceEffectsProvider);
    final outfit = _shownOutfit ?? widget.outfit ?? _currentOutfit(ref);
    final size = widget.size;
    final anchors =
        ref.watch(mascotAnchorsProvider).valueOrNull ??
            fallbackMascotAnchors;
    // Bộ nguyên con: cởi hết phụ kiện, không vẽ chồng (xem
    // Outfit.isFullBody). Trạng thái trang bị trong DB giữ
    // nguyên nên đổi bộ thường là phụ kiện hiện lại.
    final accessories = outfit.isFullBody
        ? const <ShopItem>[]
        : widget.accessories ?? _equippedAccessories(ref);

    Widget accessoryLayer(ShopItem item, MascotMood mood) {
      final canvas = size * 1.3;
      final rect = accessoryRect(
          canvas: canvas, item: item, anchors: anchors, mood: mood);
      if (rect == null) return const SizedBox.shrink();
      Widget img = GameImage(
        assetPath: item.asset,
        width: rect.width,
        height: rect.height,
        fallback: SizedBox(width: rect.width, height: rect.height),
      );
      final tilt = accessoryTiltRad(item, anchors, mood);
      if (tilt != 0) {
        img = Transform.rotate(
          angle: tilt,
          alignment:
              Alignment(item.fitPivotX * 2 - 1, item.fitPivotY * 2 - 1),
          child: img,
        );
      }
      return Positioned(left: rect.left, top: rect.top, child: img);
    }

    Widget content(bool animate) {
      final mood = animate ? _spriteMood : widget.mood;
      final asset = outfit.assetFor(mood);
      final sorted = [...accessories]
        ..sort((a, b) => accessoryDrawOrder(a).compareTo(accessoryDrawOrder(b)));
      return Stack(
        clipBehavior: Clip.none,
        children: [
          // Áo choàng (body) vẽ sau lưng cáo.
          for (final a in sorted)
            if (accessoryDrawOrder(a) == 0) accessoryLayer(a, mood),
          AnimatedSwitcher(
        duration: Duration(milliseconds: reduceEffects ? 220 : 100),
        transitionBuilder: (child, animation) {
          return AnimatedBuilder(
            animation: animation,
            builder: (_, inner) {
              final v = animation.value;
              final scale = reduceEffects ? 1.0 : 1 + 0.04 * math.sin(v * math.pi);
              return Opacity(
                opacity: v,
                child: Transform.scale(scale: scale, child: inner),
              );
            },
            child: child,
          );
        },
        child: KeyedSubtree(
          key: ValueKey(asset),
          child: Image(
            image: gameImageProvider(asset),
            width: size * 1.3,
            height: size * 1.3,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) =>
                MascotWidget(mood: mood, size: size),
          ),
        ),
          ),
          for (final a in sorted)
            if (accessoryDrawOrder(a) > 0) accessoryLayer(a, mood),
        ],
      );
    }

    if (!widget.animate) {
      return SizedBox(
        width: size,
        height: size,
        child: OverflowBox(
          maxWidth: size * 1.3,
          maxHeight: size * 1.3,
          child: content(false),
        ),
      );
    }

    return SizedBox(
      width: size,
      height: size,
      child: OverflowBox(
        maxWidth: size * 1.3,
        maxHeight: size * 1.3,
        child: AnimatedBuilder(
          animation:
              Listenable.merge([_idle, _stateCtrl, _changeCtrl, _trickCtrl]),
          builder: (context, _) {
            MascotPose pose;
            if (_changeCtrl.isAnimating) {
              pose = reduceEffects
                  ? idlePose(_idle.value * 60)
                  : _changePose(_changeCtrl.value);
            } else if (_trick != null && _trickCtrl.isAnimating) {
              pose = reduceEffects
                  ? idlePose(_idle.value * 60)
                  : trickMotion(
                      _trick!, _trickCtrl.value * trickDuration(_trick!));
            } else if (_state != null && _stateCtrl.isAnimating) {
              pose = reduceEffects
                  ? idlePose(_idle.value * 60)
                  : motionAt(
                      _state!, _stateCtrl.value * stateDuration(_state!));
            } else {
              pose = idlePose(_idle.value * 60);
              if (reduceEffects) {
                pose = MascotPose(sy: 1 + (pose.sy - 1) * 0.5);
              }
            }
            // Chớp trắng quanh mốc đổi ảnh (300 ms trong 600 ms):
            // làm trắng chính hình linh vật (F9 mục 3.4).
            double flash = 0;
            if (_changeCtrl.isAnimating && !reduceEffects) {
              final u = _changeCtrl.value;
              flash = (1 - (u - 0.5).abs() / 0.15).clamp(0.0, 1.0) * 0.9;
            }
            final stateT = _state == null
                ? 0.0
                : _stateCtrl.value * stateDuration(_state!);
            final stateU = _state == null ? 0.0 : _stateCtrl.value;
            Widget mascot = content(true);
            if (_state == MascotState.cool && !reduceEffects) {
              mascot = ShineSweep(u: stateU, child: mascot);
            }
            if (flash > 0) {
              mascot = ColorFiltered(
                colorFilter: ColorFilter.mode(
                    Colors.white.withOpacity(flash), BlendMode.srcATop),
                child: mascot,
              );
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
                    clipBehavior: Clip.none,
                    children: [
                      mascot,
                      if (!reduceEffects) ..._effects(size, stateT, stateU),
                      if (_state == MascotState.cantAfford &&
                          _bubbleText != null)
                        Positioned(
                          top: -size * 0.18,
                          right: -size * 0.25,
                          child: Container(
                            constraints:
                                BoxConstraints(maxWidth: size * 1.5),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                  color: GameColors.seaLight, width: 2),
                            ),
                            child: Text(
                              _bubbleText!,
                              style: const TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Danh mục trang phục (assets/config/outfits.json).
final outfitsProvider = FutureProvider<List<Outfit>>((ref) async {
  return loadOutfits();
});
