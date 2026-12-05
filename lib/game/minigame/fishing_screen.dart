import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../services/haptic_service.dart';
import '../../services/minigame_logic.dart';
import '../../theme/game_theme.dart';
import '../game_image.dart';
import 'mini_result_screen.dart';
import 'mini_widgets.dart';

/// Trò 1 — Câu cá số (F6): 5 vòng, chạm cá theo thứ tự tăng dần hoặc
/// giảm dần (đề ghi rõ). Không phạt khi chạm sai.
class FishingScreen extends ConsumerStatefulWidget {
  const FishingScreen({super.key});

  @override
  ConsumerState<FishingScreen> createState() => _FishingScreenState();
}

class _FishingScreenState extends ConsumerState<FishingScreen>
    with TickerProviderStateMixin {
  static const int _rounds = 5;
  static const Duration _timeLimit = Duration(seconds: 90);

  final Random _rng = Random();

  late final AnimationController _swim;
  late final AnimationController _fly;
  late final AnimationController _shake;
  late final AnimationController _stars;
  late final AnimationController _clouds;
  AnimationController? _timer;

  int _round = 0;
  List<String> _numbers = const [];
  List<int> _order = const [];
  int _nextPos = 0;
  final Set<int> _caught = {};
  final Set<int> _attemptedWrong = {};
  int _firstTryCorrect = 0;
  int _totalFish = 0;
  int _cleanRounds = 0;
  bool _roundHadWrong = false;
  int _consecutiveWrong = 0;
  int? _hintIdx;
  int? _flyingIdx;
  int? _shakeIdx;
  int? _flashIdx;
  String? _bubble;
  bool _roundDone = false;
  bool _finished = false;
  // Lớp của hồ sơ đang chọn: lớp 3 chơi bộ số tự nhiên, lớp khác
  // (mặc định 5) chơi số thập phân. Nạp bất đồng bộ lúc mở màn.
  int _grade = 5;
  Timer? _bubbleTimer;
  Timer? _hintTimer;

  bool get _ascending => _round.isEven;
  bool get _reduce => ref.read(reduceEffectsProvider);
  bool get _timerOn => ref.read(minigameTimerProvider);

  @override
  void initState() {
    super.initState();
    _swim = AnimationController(
        vsync: this, duration: const Duration(seconds: 4))
      ..repeat();
    _fly = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 450));
    _shake = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300));
    _stars = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 800));
    _clouds = AnimationController(
        vsync: this, duration: const Duration(seconds: 40))
      ..repeat();
    if (_timerOn) {
      _timer = AnimationController(vsync: this, duration: _timeLimit)
        ..forward().whenComplete(() {
          if (mounted && !_finished) _finish(timedOut: true);
        });
    }
    _loadGradeAndStart();
  }

  Future<void> _loadGradeAndStart() async {
    final grade = await ref.read(databaseProvider).activeProfileGrade();
    if (!mounted) return;
    _grade = grade;
    _startRound(0);
  }

  @override
  void dispose() {
    _bubbleTimer?.cancel();
    _hintTimer?.cancel();
    _swim.dispose();
    _fly.dispose();
    _shake.dispose();
    _stars.dispose();
    _clouds.dispose();
    _timer?.dispose();
    super.dispose();
  }

  void _startRound(int round) {
    final count = 4 + (round >= 2 ? 1 : 0) + (round == 4 ? 1 : 0);
    final numbers = makeFishingNumberSet(
        grade: _grade, round: round, rng: _rng, count: count);
    setState(() {
      _round = round;
      _numbers = numbers;
      _order = sortedOrder(numbers, ascending: _ascending);
      _nextPos = 0;
      _caught.clear();
      _attemptedWrong.clear();
      _roundHadWrong = false;
      _consecutiveWrong = 0;
      _hintIdx = null;
      _flyingIdx = null;
      _shakeIdx = null;
      _flashIdx = null;
      _roundDone = false;
      _totalFish += numbers.length;
    });
  }

  void _onTapFish(int idx) {
    if (_finished || _roundDone || _flyingIdx != null) return;
    if (_caught.contains(idx)) return;
    final sound = ref.read(soundServiceProvider);
    final haptics = ref.read(hapticServiceProvider);
    sound.playTap();
    final expected = _order[_nextPos];
    if (idx == expected) {
      // Đúng thứ tự.
      if (!_attemptedWrong.contains(idx)) _firstTryCorrect++;
      _consecutiveWrong = 0;
      _hintIdx = null;
      sound.playFishCatch();
      haptics.fire(HapticEvent.correct);
      if (_reduce) {
        _completeCatch(idx);
      } else {
        setState(() => _flyingIdx = idx);
        _fly.forward(from: 0).whenComplete(() {
          if (mounted) _completeCatch(idx);
        });
      }
    } else {
      // Sai: cá lắc + nháy cam, không phạt (DESIGN F6.3).
      _attemptedWrong.add(idx);
      _roundHadWrong = true;
      _consecutiveWrong++;
      sound.playWrong();
      haptics.fire(HapticEvent.wrong);
      // Ghi kỹ năng theo lớp: lớp 3 = so sánh số tự nhiên,
      // lớp khác = so sánh số thập phân.
      if (fishingUsesDecimals(_grade)) {
        ref.read(databaseProvider).bumpCompareDecimalWrong();
      } else {
        ref.read(databaseProvider).bumpCompareNaturalWrong();
      }
      // Gợi ý «nhiều chữ số hơn tưởng lớn hơn» chỉ dành cho số
      // thập phân — bộ số tự nhiên của lớp 3 không dùng.
      if (fishingUsesDecimals(_grade) &&
          isLengthConfusion(_numbers[idx], _numbers[expected])) {
        _showBubble('Số có nhiều chữ số hơn chưa chắc lớn hơn đâu nhé. '
            'Mình so từng hàng một!');
      }
      setState(() {
        _shakeIdx = idx;
        _flashIdx = idx;
      });
      _shake.forward(from: 0).whenComplete(() {
        if (mounted) {
          setState(() {
            _shakeIdx = null;
            _flashIdx = null;
          });
        }
      });
      if (_consecutiveWrong >= 2) {
        // Gợi ý: con cá đúng kế tiếp nhấp nháy viền accent 1 s.
        setState(() => _hintIdx = expected);
        _hintTimer?.cancel();
        _hintTimer = Timer(const Duration(seconds: 1), () {
          if (mounted) setState(() => _hintIdx = null);
        });
      }
    }
  }

  void _completeCatch(int idx) {
    setState(() {
      _caught.add(idx);
      _flyingIdx = null;
      _nextPos++;
    });
    if (_nextPos < _order.length) return;
    // Hết vòng.
    if (!_roundHadWrong) _cleanRounds++;
    setState(() => _roundDone = true);
    ref.read(soundServiceProvider).playStar();
    if (_reduce) {
      _nextRoundOrFinish();
    } else {
      _stars.forward(from: 0).whenComplete(() {
        if (mounted) _nextRoundOrFinish();
      });
    }
  }

  void _nextRoundOrFinish() {
    if (_round + 1 >= _rounds) {
      _finish(timedOut: false);
    } else {
      _startRound(_round + 1);
    }
  }

  void _finish({required bool timedOut}) {
    if (_finished) return;
    _finished = true;
    _timer?.stop();
    final caughtCount = _caught.length +
        (_round > 0 ? _totalFish - _numbers.length : 0);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MiniResultScreen(
          gameId: 'fishing',
          correct: _firstTryCorrect,
          total: _totalFish,
          recordScore: _cleanRounds,
          timedOutMessage:
              timedOut ? 'Hết giờ rồi, con bắt được $caughtCount con cá!' : null,
        ),
      ),
    );
  }

  void _showBubble(String text) {
    setState(() => _bubble = text);
    _bubbleTimer?.cancel();
    _bubbleTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _bubble = null);
    });
  }

  /// Vị trí gốc của cá [i] trong vùng bơi [size]: lưới 3 cột x 2 hàng.
  Offset _fishHome(int i, Size size) {
    final col = i % 3;
    final row = i ~/ 3;
    final x = size.width * (0.20 + 0.30 * col);
    final y = size.height * (row == 0 ? 0.30 : 0.62);
    return Offset(x, y);
  }

  Offset _swimOffset(int i, double t) {
    if (_reduce) return Offset.zero;
    // Ngang tối đa 12 dp để tâm cá luôn cách nhau ≥72 dp (DESIGN F6.3:
    // không che số của cá khác); dọc 6..12 dp.
    final phase = i * 0.37;
    final dx = 12 * sin(2 * pi * (t + phase));
    final dy = (6.0 + (i % 3) * 3.0) * cos(2 * pi * (t + phase));
    return Offset(dx, dy);
  }

  @override
  Widget build(BuildContext context) {
    // Nền theo event (phase event): event mở + có nền riêng thì
    // dùng nền đó, còn lại gradient biển thường.
    final eventBg = ref.watch(eventThemeProvider).valueOrNull?.fishingBg;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: eventBg == null
                ? const SeaGradientBackground()
                : GameImage(
                    assetPath: eventBg,
                    fit: BoxFit.cover,
                    fallback: const SeaGradientBackground(),
                  ),
          ),
          SafeArea(
          child: Column(
            children: [
              if (_timerOn && _timer != null)
                AnimatedBuilder(
                  animation: _timer!,
                  builder: (_, __) =>
                      MiniTimerBar(fraction: 1 - _timer!.value),
                ),
              _topBar(),
              _promptPill(),
              Expanded(child: _playArea()),
            ],
          ),
          ),
        ],
      ),
    );
  }

  Widget _topBar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back, color: Colors.white),
            onPressed: () => Navigator.of(context).pop(),
          ),
          const Expanded(
            child: Text(
              'Câu cá số',
              style: TextStyle(
                fontFamily: 'Baloo2',
                fontWeight: FontWeight.w700,
                fontSize: 22,
                color: Colors.white,
              ),
            ),
          ),
          // Hàng 5 chấm vòng (DESIGN F6.3).
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < _rounds; i++)
                Container(
                  width: 14,
                  height: 14,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: i < _round || (_roundDone && i == _round)
                        ? GameColors.correct
                        : Colors.white.withOpacity(0.6),
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _promptPill() {
    final first = _ascending ? 'BÉ' : 'LỚN';
    final second = _ascending ? 'LỚN' : 'BÉ';
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.5),
        borderRadius: BorderRadius.circular(24),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: RichText(
          text: TextSpan(
            style: const TextStyle(
              fontFamily: 'Nunito',
              fontWeight: FontWeight.w700,
              fontSize: 20,
              color: GameColors.ink,
            ),
            children: [
              const TextSpan(text: 'Chạm cá từ '),
              TextSpan(
                text: first,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              const TextSpan(text: ' đến '),
              TextSpan(
                text: second,
                style: const TextStyle(fontWeight: FontWeight.w900),
              ),
              const TextSpan(text: ' →'),
            ],
          ),
        ),
      ),
    );
  }

  Widget _playArea() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        final bucketCenter = Offset(size.width / 2, size.height - 56);
        return Stack(
          children: [
            // Mây trôi chậm.
            AnimatedBuilder(
              animation: _clouds,
              builder: (_, __) {
                final w = size.width + 240;
                return Stack(
                  children: [
                    for (var i = 0; i < 3; i++)
                      Positioned(
                        top: 8.0 + i * 34,
                        left: ((_clouds.value * w + i * w / 3) % w) - 120,
                        child: GameImage(
                          assetPath:
                              'assets/images/map/cloud_${i + 1}.webp',
                          width: 110,
                          height: 56,
                          fallback: const SizedBox.shrink(),
                        ),
                      ),
                  ],
                );
              },
            ),
            // Cá.
            AnimatedBuilder(
              animation: Listenable.merge([_swim, _fly, _shake]),
              builder: (_, __) {
                return Stack(
                  children: [
                    for (var i = 0; i < _numbers.length; i++)
                      if (!_caught.contains(i)) _fishAt(i, size, bucketCenter),
                  ],
                );
              },
            ),
            // Sao vọt khi hết vòng.
            if (_roundDone && !_reduce)
              Positioned(
                left: size.width / 2 - 90,
                bottom: 90,
                width: 180,
                height: 90,
                child: AnimatedBuilder(
                  animation: _stars,
                  builder: (_, __) =>
                      CustomPaint(painter: StarBurstPainter(t: _stars.value)),
                ),
              ),
            // Xô gỗ.
            Positioned(
              left: size.width / 2 - 48,
              bottom: 8,
              width: 96,
              height: 96,
              child: AnimatedBuilder(
                animation: _swim,
                builder: (_, child) => Transform.translate(
                  offset: Offset(
                      0, _reduce ? 0 : 3 * sin(2 * pi * _swim.value)),
                  child: child,
                ),
                child: const CustomPaint(painter: BucketPainter()),
              ),
            ),
            // Bong bóng gợi ý của linh vật.
            if (_bubble != null)
              Positioned(
                left: 24,
                right: 24,
                bottom: 116,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Text(
                    _bubble!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: GameColors.ink,
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _fishAt(int i, Size size, Offset bucketCenter) {
    final home = _fishHome(i, size);
    var pos = home + _swimOffset(i, _swim.value);
    // Cá đang bay vào xô: nội suy parabol từ vị trí gốc tới xô.
    if (_flyingIdx == i) {
      final t = _fly.value;
      final lift = sin(t * pi) * 60;
      pos = Offset(
        home.dx + (bucketCenter.dx - home.dx) * t,
        home.dy + (bucketCenter.dy - home.dy) * t - lift,
      );
    }
    // Cá chạm sai: lắc ngang ±6 dp x3 trong 300 ms.
    var shakeDx = 0.0;
    if (_shakeIdx == i) {
      shakeDx = 6 * sin(_shake.value * pi * 6) * (1 - _shake.value);
    }
    const fishW = 110.0;
    return Positioned(
      left: pos.dx - fishW / 2 + shakeDx,
      top: pos.dy - fishW * 0.36,
      child: GestureDetector(
        onTap: () => _onTapFish(i),
        child: FishNumber(
          label: _numbers[i],
          hueDegrees: (i * 55) % 360,
          size: fishW,
          highlight: _hintIdx == i,
          flashWrong: _flashIdx == i,
        ),
      ),
    );
  }
}
