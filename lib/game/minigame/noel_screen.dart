import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../services/haptic_service.dart';
import '../../theme/game_theme.dart';
import '../game_image.dart';
import 'mini_widgets.dart';
import 'noel_logic.dart';
import 'noel_result_screen.dart';
import 'noel_widgets.dart';

/// Mini game mùa vụ «Châu rơi Noel»: quả châu mang phép tính cộng/trừ
/// phạm vi 20 rơi từ trên xuống trong 60 giây; bé chạm đúng giỏ quà
/// đáp án trước khi châu chạm đất thì châu treo lên cây. Chạm sai
/// hoặc để châu rơi xuống đất thì châu tan thành tuyết, không điểm,
/// quả mới rơi tiếp ngay. Độ khó + tốc độ rơi tăng dần theo thời gian.
class NoelScreen extends ConsumerStatefulWidget {
  const NoelScreen({super.key});

  @override
  ConsumerState<NoelScreen> createState() => _NoelScreenState();
}

enum _Phase { falling, hanging, melting, done }

class _NoelScreenState extends ConsumerState<NoelScreen>
    with TickerProviderStateMixin {
  static const _ornamentAssets = [
    'assets/images/minigame/ornament_red.webp',
    'assets/images/minigame/ornament_gold.webp',
    'assets/images/minigame/ornament_blue.webp',
  ];

  /// Vị trí treo châu lên cây (tỉ lệ trong vùng chơi, quanh thân cây
  /// của ảnh nền). Đủ chỗ cho một lượt chơi giỏi; quá số này thì
  /// quay vòng chồng lên vị trí cũ.
  static const _hangSpots = <Offset>[
    Offset(0.50, 0.16),
    Offset(0.42, 0.26),
    Offset(0.58, 0.28),
    Offset(0.36, 0.38),
    Offset(0.52, 0.40),
    Offset(0.64, 0.42),
    Offset(0.30, 0.50),
    Offset(0.46, 0.54),
    Offset(0.60, 0.56),
    Offset(0.70, 0.52),
    Offset(0.38, 0.64),
    Offset(0.54, 0.68),
    Offset(0.66, 0.66),
    Offset(0.28, 0.62),
    Offset(0.44, 0.76),
    Offset(0.58, 0.78),
    Offset(0.34, 0.74),
    Offset(0.70, 0.74),
  ];

  final Random _rng = Random();

  late final AnimationController _clock;
  late final AnimationController _fall;
  late final AnimationController _hang;
  late final AnimationController _melt;

  NoelQuestion? _question;
  String _ornamentAsset = _ornamentAssets.first;
  double _xFraction = 0.5;
  _Phase _phase = _Phase.falling;
  int _correct = 0;
  int _total = 0;
  int _combo = 0;
  bool _finished = false;

  /// Bậc khó tăng dần của hồ sơ (0 = dễ nhất): đủ 5 ván liên tục
  /// đạt ≥ 5 xu thì lên 1 bậc, châu rơi nhanh hơn theo bậc.
  int _difficultyLevel = 0;

  final List<String> _hung = [];
  int? _flashIndex;
  NoelBasketState _flashState = NoelBasketState.normal;

  // Tọa độ (tỉ lệ vùng chơi) của hoạt hình treo châu.
  Offset _hangFrom = Offset.zero;
  Offset _hangTo = Offset.zero;

  bool get _reduce => ref.read(reduceEffectsProvider);
  double get _elapsed => _clock.value * noelRoundSeconds;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
        vsync: this, duration: const Duration(seconds: noelRoundSeconds));
    _fall = AnimationController(vsync: this, duration: const Duration(seconds: 3));
    _hang = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 320));
    _melt = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 260));
    // Đọc bậc khó của hồ sơ trước khi quả châu đầu tiên rơi; đọc
    // lỗi thì chơi ở bậc 0 (dễ nhất) như ván đầu.
    _loadDifficultyThenStart();
  }

  Future<void> _loadDifficultyThenStart() async {
    try {
      final state = await ref
          .read(databaseProvider)
          .minigameDifficultyState(noelGameId);
      _difficultyLevel = state.level;
    } catch (_) {
      _difficultyLevel = 0;
    }
    if (!mounted || _finished) return;
    _clock.forward().whenComplete(() {
      if (mounted && !_finished) _finish();
    });
    _spawn();
  }

  @override
  void dispose() {
    _clock.dispose();
    _fall.dispose();
    _hang.dispose();
    _melt.dispose();
    super.dispose();
  }

  void _spawn() {
    if (_finished) return;
    final level = noelLevelForElapsed(_elapsed);
    setState(() {
      _question = makeNoelQuestion(level, _rng);
      _ornamentAsset =
          _ornamentAssets[_rng.nextInt(_ornamentAssets.length)];
      _xFraction = 0.18 + _rng.nextDouble() * 0.64;
      _phase = _Phase.falling;
      _flashIndex = null;
      _flashState = NoelBasketState.normal;
      _total++;
    });
    _fall.duration = Duration(
        milliseconds: (noelFallSeconds(_elapsed,
                    difficultyLevel: _difficultyLevel) *
                1000)
            .round());
    _fall.forward(from: 0).whenComplete(() {
      if (mounted && !_finished && _phase == _Phase.falling) {
        _startMelt();
      }
    });
  }

  /// Vị trí hiện tại của quả châu (tỉ lệ vùng chơi) để bắt đầu treo/tan.
  Offset _currentOrnamentCenter(double fallValue) {
    // Tâm châu theo chiều dọc: rơi từ mép trên tới sát đáy vùng chơi.
    return Offset(_xFraction, 0.06 + fallValue * 0.88);
  }

  void _onTapBasket(int index, int value) {
    if (_finished || _phase != _Phase.falling || _question == null) return;
    final sound = ref.read(soundServiceProvider);
    final haptics = ref.read(hapticServiceProvider);
    if (value == _question!.answer) {
      _correct++;
      _combo++;
      sound.playCorrect(combo: _combo);
      haptics.fire(HapticEvent.correct);
      _fall.stop();
      setState(() {
        _flashIndex = index;
        _flashState = NoelBasketState.correctFlash;
      });
      if (_reduce) {
        _hung.add(_ornamentAsset);
        _spawn();
        return;
      }
      _hangFrom = _currentOrnamentCenter(_fall.value);
      _hangTo = _hangSpots[_hung.length % _hangSpots.length];
      setState(() => _phase = _Phase.hanging);
      _hang.forward(from: 0).whenComplete(() {
        if (!mounted || _finished) return;
        _hung.add(_ornamentAsset);
        _spawn();
      });
    } else {
      _combo = 0;
      sound.playWrong();
      haptics.fire(HapticEvent.wrong);
      setState(() {
        _flashIndex = index;
        _flashState = NoelBasketState.wrongFlash;
      });
      _startMelt();
    }
  }

  void _startMelt() {
    if (_finished) return;
    _fall.stop();
    _combo = 0;
    if (_reduce) {
      _spawn();
      return;
    }
    setState(() => _phase = _Phase.melting);
    _melt.forward(from: 0).whenComplete(() {
      if (mounted && !_finished) _spawn();
    });
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _fall.stop();
    _hang.stop();
    _melt.stop();
    setState(() => _phase = _Phase.done);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) =>
            NoelResultScreen(correct: _correct, total: _total),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF16255C),
      body: Stack(
        fit: StackFit.expand,
        children: [
          const GameImage(
            assetPath: 'assets/images/scenes/noel_bg.webp',
            fit: BoxFit.cover,
            fallback: ColoredBox(color: Color(0xFF16255C)),
          ),
          SafeArea(
            child: Column(
              children: [
                _buildHud(context),
                Expanded(child: _buildPlayArea()),
                _buildBaskets(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHud(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
      child: Row(
        children: [
          IconButton(
            iconSize: 30,
            color: Colors.white,
            icon: const Icon(Icons.arrow_back),
            tooltip: 'Về sân chơi',
            onPressed: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: AnimatedBuilder(
              animation: _clock,
              builder: (context, _) {
                final remain = noelRoundSeconds - _elapsed;
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MiniTimerBar(fraction: 1 - _clock.value),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerLeft,
                            child: Text(
                              'Còn ${remain.ceil()} giây',
                              style: _hudTextStyle,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.circle,
                            size: 14, color: GameColors.accent),
                        const SizedBox(width: 4),
                        Flexible(
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            alignment: Alignment.centerRight,
                            child:
                                Text('Đúng: $_correct', style: _hudTextStyle),
                          ),
                        ),
                      ],
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  static const _hudTextStyle = TextStyle(
    fontFamily: 'Baloo2',
    fontWeight: FontWeight.w700,
    fontSize: 17,
    color: Colors.white,
    shadows: [Shadow(color: GameColors.ink, offset: Offset(1, 1))],
  );

  Widget _buildPlayArea() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;
        const ornamentSize = 116.0;
        return Stack(
          clipBehavior: Clip.none,
          children: [
            // Châu đã treo lên cây.
            for (var i = 0; i < _hung.length; i++)
              Positioned(
                left: _hangSpots[i % _hangSpots.length].dx * w - 15,
                top: _hangSpots[i % _hangSpots.length].dy * h - 15,
                child: NoelHungOrnament(assetPath: _hung[i]),
              ),
            if (_question != null && _phase != _Phase.done)
              AnimatedBuilder(
                animation: Listenable.merge([_fall, _hang, _melt]),
                builder: (context, _) {
                  final (Offset center, double scale, double opacity) =
                      switch (_phase) {
                    _Phase.falling => (
                        _currentOrnamentCenter(_fall.value),
                        1.0,
                        1.0
                      ),
                    _Phase.hanging => (
                        Offset.lerp(_hangFrom, _hangTo, _hang.value)!,
                        1.0 - 0.72 * _hang.value,
                        1.0
                      ),
                    _Phase.melting => (
                        _currentOrnamentCenter(_fall.value),
                        1.0 - 0.5 * _melt.value,
                        1.0 - _melt.value
                      ),
                    _Phase.done => (Offset.zero, 1.0, 0.0),
                  };
                  final size = ornamentSize * scale;
                  return Positioned(
                    left: center.dx * w - size / 2,
                    top: center.dy * h - size / 2,
                    child: Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: NoelOrnament(
                        label: _question!.label,
                        assetPath: _ornamentAsset,
                        size: size,
                      ),
                    ),
                  );
                },
              ),
            // Pháo tuyết khi treo châu thành công (tắt khi giảm hiệu ứng).
            if (!_reduce && _phase == _Phase.hanging)
              AnimatedBuilder(
                animation: _hang,
                builder: (context, _) {
                  final center =
                      Offset.lerp(_hangFrom, _hangTo, _hang.value)!;
                  return Positioned(
                    left: center.dx * w - 60,
                    top: center.dy * h - 60,
                    child: FireworkBurst(u: _hang.value, size: 120),
                  );
                },
              ),
          ],
        );
      },
    );
  }

  Widget _buildBaskets() {
    final choices = _question?.choices ?? const <int>[];
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 14),
      child: Row(
        children: [
          for (var i = 0; i < choices.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: NoelAnswerBasket(
                label: '${choices[i]}',
                state: _flashIndex == i
                    ? _flashState
                    : NoelBasketState.normal,
                onTap: _phase == _Phase.falling
                    ? () => _onTapBasket(i, choices[i])
                    : null,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
