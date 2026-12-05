import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../models/question.dart';
import '../../providers/app_providers.dart';
import '../../services/haptic_service.dart';
import '../../services/scoring.dart';
import '../../theme/game_theme.dart';
import '../../widgets/figure_view.dart';
import '../game_image.dart';
import '../../widgets/fraction_view.dart';
import 'mini_result_screen.dart';
import 'mini_widgets.dart';

/// Trò 2 — Đại bác (F6): 10 câu mcq/true_false từ các đảo đã mở,
/// đáp án trên thùng gỗ, chạm thùng để bắn.
class CannonScreen extends ConsumerStatefulWidget {
  const CannonScreen({super.key});

  @override
  ConsumerState<CannonScreen> createState() => _CannonScreenState();
}

class _CannonScreenState extends ConsumerState<CannonScreen>
    with TickerProviderStateMixin {
  static const Duration _timeLimit = Duration(seconds: 120);

  final Random _rng = Random();

  late final AnimationController _bob;
  late final AnimationController _aim;
  late final AnimationController _shot;
  late final AnimationController _burst;
  late final AnimationController _bounce;
  AnimationController? _timer;

  List<Question>? _questions;
  bool _loading = true;
  bool _emptyPool = false;
  int _index = 0;
  List<String> _options = const [];
  int _correct = 0;
  int _answered = 0;
  int _combo = 0;
  bool _busy = false; // đang bắn / đang chờ sang câu kế
  bool _finished = false;

  double _cannonAngle = 0;
  double _cannonFrom = 0;
  double _cannonTo = 0;
  int? _targetIdx;
  int? _explodedIdx;
  int? _bouncedIdx;
  bool _showCorrect = false;
  Timer? _nextTimer;

  bool get _reduce => ref.read(reduceEffectsProvider);
  bool get _timerOn => ref.read(minigameTimerProvider);
  Question? get _question =>
      (_questions == null || _index >= _questions!.length)
          ? null
          : _questions![_index];

  @override
  void initState() {
    super.initState();
    _bob = AnimationController(
        vsync: this, duration: const Duration(seconds: 3))
      ..repeat();
    _aim = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 250));
    _shot = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 350));
    _burst = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _bounce = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    if (_timerOn) {
      _timer = AnimationController(vsync: this, duration: _timeLimit)
        ..forward().whenComplete(() {
          if (mounted && !_finished) _finish(timedOut: true);
        });
    }
    _load();
  }

  @override
  void dispose() {
    _nextTimer?.cancel();
    _bob.dispose();
    _aim.dispose();
    _shot.dispose();
    _burst.dispose();
    _bounce.dispose();
    _timer?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final db = ref.read(databaseProvider);
    final islands = await ref.read(islandsProvider.future);
    final progress = await ref.read(islandProgressProvider.future);
    final pool = <Question>[];
    for (final entry in islands.entries) {
      final unlocked = progress[entry.key]?.unlocked ?? false;
      if (!unlocked) continue;
      for (final q in entry.value.questions) {
        if (q.type == QuestionType.mcq || q.type == QuestionType.trueFalse) {
          pool.add(q);
        }
      }
    }
    final answered = await db.answeredQuestionIds();
    final wrong = await db.wrongQuestionIds();
    final picked =
        selectPracticeQuestions(pool, answered, wrong, count: 10);
    if (!mounted) return;
    setState(() {
      _questions = picked;
      _emptyPool = picked.isEmpty;
      _loading = false;
      if (picked.isNotEmpty) _options = _optionsFor(picked.first);
    });
  }

  List<String> _optionsFor(Question q) {
    if (q.type == QuestionType.trueFalse) {
      return ['Đúng', 'Sai']..shuffle(_rng);
    }
    return shuffledOptions(q, random: _rng);
  }

  String _answerText(Question q) => '${q.answerRaw}';

  Future<void> _onTapBarrel(int idx, Size size) async {
    final q = _question;
    if (q == null || _busy || _finished) return;
    _busy = true;
    final sound = ref.read(soundServiceProvider);
    final haptics = ref.read(hapticServiceProvider);
    sound.playTap();

    // Góc nòng hướng tới thùng: thùng xếp ngang giữa màn.
    final n = _options.length;
    final frac = n <= 1 ? 0.5 : idx / (n - 1);
    final targetX = size.width * (0.14 + 0.72 * frac);
    final cannonX = size.width / 2;
    final dx = targetX - cannonX;
    final dy = size.height * 0.45;
    _cannonFrom = _cannonAngle;
    _cannonTo = atan2(dx, dy);
    _targetIdx = idx;

    if (!_reduce) {
      await _aim.forward(from: 0);
      if (!mounted) return;
      setState(() => _cannonAngle = _cannonTo);
    } else {
      setState(() => _cannonAngle = _cannonTo);
    }
    sound.playCannon();
    if (!_reduce) {
      await _shot.forward(from: 0);
      if (!mounted) return;
    }

    final ok = checkAnswer(q, _options[idx]);
    _answered++;
    if (ok) {
      _correct++;
      _combo++;
    } else {
      _combo = 0;
    }
    // Ghi log + nhiệm vụ + hộp ôn/skill_window giống Luyện tập.
    final db = ref.read(databaseProvider);
    await db.logAnswer(q.id, ok, 'minigame');
    await ref.read(questServiceProvider).onAnswer(
          ok: ok,
          comboAfter: _combo,
          skill: q.tags.isEmpty ? null : q.tags.first,
          mode: 'minigame',
        );
    if (!mounted) return;

    if (ok) {
      sound.playBarrelPop();
      sound.playCorrect(combo: _combo);
      haptics.fire(HapticEvent.correct);
      setState(() => _explodedIdx = idx);
      if (!_reduce) _burst.forward(from: 0);
      _nextTimer = Timer(const Duration(milliseconds: 700), _next);
    } else {
      sound.playWrong();
      haptics.fire(HapticEvent.wrong);
      setState(() {
        _bouncedIdx = idx;
        _showCorrect = true;
      });
      if (!_reduce) _bounce.forward(from: 0);
      _nextTimer = Timer(const Duration(milliseconds: 1400), _next);
    }
  }

  void _next() {
    if (!mounted || _finished) return;
    final total = _questions!.length;
    if (_index + 1 >= total) {
      _finish(timedOut: false);
      return;
    }
    setState(() {
      _index++;
      _options = _optionsFor(_questions![_index]);
      _busy = false;
      _targetIdx = null;
      _explodedIdx = null;
      _bouncedIdx = null;
      _showCorrect = false;
      _cannonAngle = 0;
    });
  }

  void _finish({required bool timedOut}) {
    if (_finished) return;
    _finished = true;
    _timer?.stop();
    _nextTimer?.cancel();
    final total = timedOut ? _answered : (_questions?.length ?? 0);
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => MiniResultScreen(
          gameId: 'cannon',
          correct: _correct,
          total: total,
          recordScore: _correct,
          timedOutMessage:
              timedOut ? 'Hết giờ rồi, con làm được $_answered câu!' : null,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Nền theo event (phase event): event mở + có nền riêng thì
    // dùng nền đó, còn lại gradient biển thường.
    final eventBg = ref.watch(eventThemeProvider).valueOrNull?.cannonBg;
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
              Expanded(child: _body()),
            ],
          ),
          ),
        ],
      ),
    );
  }

  Widget _topBar() {
    final total = _questions?.length ?? 0;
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
              'Đại bác',
              style: TextStyle(
                fontFamily: 'Baloo2',
                fontWeight: FontWeight.w700,
                fontSize: 22,
                color: Colors.white,
              ),
            ),
          ),
          if (total > 0)
            Text(
              'Câu ${_index + 1}/$total',
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w800,
                fontSize: 16,
                color: Colors.white,
              ),
            ),
        ],
      ),
    );
  }

  Widget _body() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: Colors.white),
      );
    }
    if (_emptyPool) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Chưa có câu hỏi nào để bắn. Con học một bài trước nhé!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Nunito',
                  fontWeight: FontWeight.w700,
                  fontSize: 18,
                  color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 56,
                child: FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  style: FilledButton.styleFrom(
                    backgroundColor: GameColors.accent,
                    foregroundColor: Colors.white,
                  ),
                  child: const Text('Về sân chơi'),
                ),
              ),
            ],
          ),
        ),
      );
    }
    final q = _question!;
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        // fit expand: Stack lớp phủ toàn màn phải luôn đầy khung.
        // Mặc định (loose) Stack co theo con không-Positioned lớn nhất —
        // con duy nhất là lớp đạn; đạn xong nó thành SizedBox.shrink
        // khiến Stack sập chiều rộng về 0, cắt sạch thùng + pháo hoa
        // đúng lúc nổ (lỗi test thật 30/11).
        return Stack(
          fit: StackFit.expand,
          children: [
            // Thẻ câu hỏi trên cùng.
            Positioned(
              top: 8,
              left: 16,
              right: 16,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RichMathText(q.prompt,
                        fontSize: 20, fontWeight: FontWeight.w600),
                    if (q.figure != null) ...[
                      const SizedBox(height: 8),
                      SizedBox(
                        width: 120,
                        height: 120,
                        child: FigureView(figure: q.figure!),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            // Hàng thùng giữa màn.
            Positioned(
              left: 0,
              right: 0,
              top: size.height * 0.42,
              child: AnimatedBuilder(
                animation: Listenable.merge([_bob, _burst, _bounce]),
                builder: (_, __) => Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (var i = 0; i < _options.length; i++)
                      _barrelAt(i, q, size),
                  ],
                ),
              ),
            ),
            // Đạn bay: viên đạn to + vệt đuôi sáng phía sau.
            if (_targetIdx != null && !_reduce)
              AnimatedBuilder(
                animation: _shot,
                builder: (_, __) {
                  if (!_shot.isAnimating) return const SizedBox.shrink();
                  final n = _options.length;
                  final frac =
                      n <= 1 ? 0.5 : _targetIdx! / (n - 1);
                  final tx = size.width * (0.14 + 0.72 * frac);
                  final ty = size.height * 0.42 + 60;
                  final sx = size.width / 2;
                  final sy = size.height - 130;
                  Offset at(double t) => Offset(
                        sx + (tx - sx) * t,
                        sy + (ty - sy) * t - sin(t * pi) * 40,
                      );
                  final t = _shot.value;
                  final head = at(t);
                  return Stack(
                    children: [
                      // Vệt đuôi: 3 chấm mờ dần phía sau đạn.
                      for (var k = 3; k >= 1; k--)
                        if (t - k * 0.07 > 0)
                          Positioned(
                            left: at(t - k * 0.07).dx - (12 - k * 2.5),
                            top: at(t - k * 0.07).dy - (12 - k * 2.5),
                            child: Container(
                              width: 24 - k * 5,
                              height: 24 - k * 5,
                              decoration: BoxDecoration(
                                color: GameColors.sand
                                    .withOpacity(0.55 - k * 0.12),
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      Positioned(
                        left: head.dx - 12,
                        top: head.dy - 12,
                        child: Container(
                          width: 24,
                          height: 24,
                          decoration: BoxDecoration(
                            color: GameColors.ink,
                            shape: BoxShape.circle,
                            border: Border.all(
                                color: Colors.white.withOpacity(0.85),
                                width: 2),
                          ),
                        ),
                      ),
                    ],
                  );
                },
              ),
            // Đại bác ở giữa đáy.
            Positioned(
              left: size.width / 2 - 70,
              bottom: 8,
              width: 140,
              height: 140,
              child: AnimatedBuilder(
                animation: Listenable.merge([_aim, _shot]),
                builder: (_, __) {
                  final angle = _aim.isAnimating
                      ? _cannonFrom +
                          (_cannonTo - _cannonFrom) * _aim.value
                      : _cannonAngle;
                  final recoil = _shot.isAnimating
                      ? sin(_shot.value * pi) * 0.5
                      : 0.0;
                  return CustomPaint(
                    painter: CannonPainter(angle: angle, recoil: recoil),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _barrelAt(int i, Question q, Size size) {
    // Cỡ thùng co theo chiều rộng màn để 4 thùng luôn vừa (luật F0);
    // DESIGN 72 dp là cỡ tối đa ở màn rộng.
    final barrelSize = min(72.0, (size.width - 16) / _options.length - 24);
    if (_explodedIdx == i) {
      // Thùng trúng đạn: giữ hình thùng vỡ mờ (không biến mất trắng)
      // + pháo hoa nổ tràn khung phía trên (600 ms). reduce_effects
      // thì chỉ mờ thùng.
      return Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: 0.35,
            child: BarrelAnswer(label: _options[i], size: barrelSize),
          ),
          if (!_reduce)
            Positioned(
              left: -(barrelSize * 0.6),
              top: -(barrelSize * 0.6),
              child: FireworkBurst(
                u: _burst.value,
                size: barrelSize * 2.2,
              ),
            ),
        ],
      );
    }
    final bobDy =
        _reduce ? 0.0 : 5 * sin(2 * pi * _bob.value + i * 1.3);
    var bounceDx = 0.0;
    if (_bouncedIdx == i && _showCorrect && !_reduce) {
      // Thùng bị bắn sai: nảy ra xa rồi lắc nhẹ về chỗ (400 ms).
      final dir = i.isEven ? -1.0 : 1.0;
      bounceDx = dir * 16 * sin(_bounce.value * pi) *
          (1 - 0.4 * _bounce.value);
    }
    final isCorrectAnswer = _options[i] == _answerText(q);
    return Transform.translate(
      offset: Offset(bounceDx, bobDy),
      child: GestureDetector(
        onTap: () => _onTapBarrel(i, size),
        child: BarrelAnswer(
          label: _options[i],
          size: barrelSize,
          highlightCorrect: _showCorrect && isCorrectAnswer,
        ),
      ),
    );
  }
}
