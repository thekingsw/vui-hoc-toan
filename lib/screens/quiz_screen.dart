import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/island_catalog.dart';
import '../game/boss/boss_arena.dart';
import '../game/boss/boss_escape_actions.dart';
import '../game/boss/boss_logic.dart';
import '../game/focus_lock_guard.dart';
import '../game/question_play_area.dart';
import '../game/scene/scene_config.dart';
import '../game/shop/rewards.dart';
import '../models/question.dart';
import '../game/mascot/mascot_controller.dart';
import '../providers/app_providers.dart';
import '../services/event_sync_service.dart';
import '../services/haptic_service.dart';
import '../services/practice_flow_logic.dart';
import '../services/quest_logic.dart';
import '../services/scoring.dart';
import '../services/stats_event_logic.dart';
import 'result_screen.dart';

/// Thử thách cấp đảo (boss/Quiz):
/// rút phân tầng 4 mức 1 + 6 mức 2 từ kho boss 20 câu.
/// Đồng hồ cát nhỏ — hết giờ không thua (SPEC giao diện mục 6).
/// Sao: ≥9 = 3, ≥8 = 2, ≥6 = 1. Lưu sao tốt nhất theo đảo.
class QuizScreen extends ConsumerStatefulWidget {
  const QuizScreen({super.key, required this.island, required this.meta});

  final IslandData island;
  final IslandMeta meta;

  @override
  ConsumerState<QuizScreen> createState() => _QuizScreenState();
}

class _QuizScreenState extends ConsumerState<QuizScreen> {
  List<Question>? _questions;
  int _index = 0;
  final Map<int, bool> _results = {};
  int _combo = 0;
  bool _settled = false;
  int _elapsedSeconds = 0;
  Timer? _timer;
  int _coinsEarned = 0;
  int _coinFlyKey = 0;

  /// Theo dõi từng câu cho log thống kê; làm lại lượt thì tạo mới.
  RoundTracker _tracker = RoundTracker(allowRetry: false);

  // F5: trạng thái boss thanh máu.
  IslandSceneConfig? _scene;
  int _hits = 0;
  bool? _lastCorrect;
  int _answerSeq = 0;
  BossFinish _bossFinished = BossFinish.none;
  bool _finishing = false;
  // F5.4: <6 đúng → boss chạy thoát, hiện hai nút «Làm lại»/«Ôn bài»
  // ngay tại màn boss thay vì sang ResultScreen.
  bool _showEscapeActions = false;
  // Đổi key BossArena mỗi lượt làm lại để sân boss về trạng thái mới
  // (thanh máu đầy, boss nhấp nhô lại).
  int _runId = 0;

  /// Mở rương bất ngờ ở combo 5: nhận 3–5 xu, 1 lần/lượt, tối đa
  /// [maxComboChestsPerDay] rương có xu mỗi ngày — chạm trần thì
  /// rương vẫn mở ra lời khen nhưng 0 xu.
  Future<int> _claimComboChest(String sessionId) async {
    final db = ref.read(databaseProvider);
    final date = todayString(DateTime.now());
    final claimedToday = await db.countRewards(comboChestDayPrefix(date));
    if (!canClaimComboChest(claimedToday)) {
      ref.read(soundServiceProvider).playChest();
      return 0;
    }
    final amount = comboChestCoins(Random());
    final claimed =
        await db.claimReward(comboChestKeyForDay(sessionId, date), amount);
    if (!claimed) return 0;
    ref.read(soundServiceProvider).playChest();
    ref.read(soundServiceProvider).playCoin();
    if (mounted) {
      setState(() => _coinsEarned += amount);
      ref.read(progressRefreshProvider.notifier).state++;
    }
    return amount;
  }

  /// Nhận xu câu đúng lần đầu (mỗi câu chỉ 1 lần — reward_log chống lặp).
  Future<void> _claimFirstCorrect(Question q) async {
    final db = ref.read(databaseProvider);
    final claimed =
        await db.claimReward(questionRewardKey(q.id), coinFirstCorrect);
    if (claimed && mounted) {
      ref.read(soundServiceProvider).playCoin();
      setState(() {
        _coinsEarned += coinFirstCorrect;
        _coinFlyKey++;
      });
      ref.read(progressRefreshProvider.notifier).state++;
    }
  }

  @override
  void initState() {
    super.initState();
    // Vào màn câu hỏi thì tắt nhạc nền, chỉ còn SFX (F1).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) ref.read(soundServiceProvider).pauseAmbience();
    });
    unawaited(_loadBossQuestions());
    // F5: nạp cấu hình boss của đảo (sprite/tên/màu).
    loadSceneConfig(widget.island.islandId).then((config) {
      if (mounted && config != null) setState(() => _scene = config);
    });
  }

  Future<void> _loadBossQuestions() async {
    final counts = await ref.read(databaseProvider).bossSeenCounts();
    if (!mounted) return;
    setState(() {
      _questions = selectQuizQuestions(
        widget.island.bossQuestions,
        seenCounts: counts,
      );
    });
    _questionShown();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() => _elapsedSeconds++);
    });
  }

  void _questionShown() {
    final questions = _questions!;
    if (questions.isEmpty) return;
    _tracker.questionShown(_index);
    unawaited(ref.read(databaseProvider).recordQuestionExposure(
          questions[_index].id,
          kind: 'boss',
        ));
  }

  @override
  void dispose() {
    ref.read(soundServiceProvider).resumeAmbience();
    _timer?.cancel();
    super.dispose();
  }

  String get _timeText {
    final m = _elapsedSeconds ~/ 60;
    final s = _elapsedSeconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Future<void> _finish() async {
    if (_finishing) return;
    _finishing = true;
    _timer?.cancel();
    final questions = _questions!;
    // F5: chạy cảnh kết thúc boss trước khi ghi kết quả/chuyển màn.
    // ≥6 đúng: boss gục + boss_defeat + rung heavy → sang ResultScreen
    // như cũ. <6: boss chạy thoát, ghi kết quả xong thì hiện hai nút
    // «Làm lại»/«Ôn bài» ngay tại màn boss (DESIGN F5.4).
    final correctCount = _results.values.where((ok) => ok).length;
    final passed = correctCount >= 6;
    if (passed) {
      setState(() => _bossFinished = BossFinish.defeated);
      ref.read(soundServiceProvider).playBossDefeat();
      ref.read(hapticServiceProvider).fire(HapticEvent.chest);
      await Future<void>.delayed(const Duration(milliseconds: 1600));
    } else {
      setState(() => _bossFinished = BossFinish.escaped);
      await Future<void>.delayed(const Duration(milliseconds: 1400));
    }
    if (!mounted) return;
    final db = ref.read(databaseProvider);
    final quest = ref.read(questServiceProvider);
    int correct = 0;
    var combo = 0;
    final wrongQuestions = <Question>[];
    for (var i = 0; i < questions.length; i++) {
      // Câu bị bỏ qua bằng công tắc phụ huynh: không ghi log,
      // không tính sai, không đụng combo/nhiệm vụ.
      if (!_results.containsKey(i)) continue;
      final ok = _results[i] ?? false;
      if (ok) {
        correct++;
        combo++;
      } else {
        wrongQuestions.add(questions[i]);
        combo = 0;
      }
      await db.logAnswer(questions[i].id, ok, 'quiz');
      await quest.onAnswer(
        ok: ok,
        comboAfter: combo,
        skill: questions[i].tags.isEmpty ? null : questions[i].tags.first,
        mode: 'quiz',
      );
    }
    final stars = starsFor(correct, total: questions.length);
    // Lần đầu đạt ≥1 sao: mở đảo mới + thuyền chạy khi về bản đồ.
    final progressBefore = await db.allIslandProgress();
    final prevBest = progressBefore[widget.island.islandId]?.bestStars ?? 0;
    final firstCompletion = prevBest == 0 && stars >= 1;
    await db.saveBestStars(widget.island.islandId, stars);
    // Xu theo máu đã đánh (mỗi mốc máu nhận 1 lần, trả phần chênh).
    for (final (key, amount)
        in bossHpClaims(widget.island.islandId, correct, questions.length)) {
      if (await db.claimReward(key, amount)) _coinsEarned += amount;
    }
    if (firstCompletion) {
      await db.markIslandCompleted(widget.island.islandId);
      ref.read(soundServiceProvider).playUnlock();
    }
    if (stars >= 1) {
      // Mở đảo kế tiếp trong cùng lớp của đảo vừa chơi.
      final ids = islandOrderIdsForGrade(widget.meta.grade);
      final idx = ids.indexOf(widget.island.islandId);
      if (idx >= 0 && idx + 1 < ids.length) {
        await db.unlockNextIsland(widget.island.islandId, ids[idx + 1]);
        if (firstCompletion) {
          ref.read(pendingSailProvider.notifier).state = ids[idx + 1];
        }
      }
    }
    await checkBadges(ref);
    // Log thống kê lượt boss (kể cả khi boss chạy thoát — lượt đã
    // chơi thật) rồi mới rẽ nhánh kết quả.
    await logRoundAndSync(
      db,
      tracker: _tracker,
      questions: questions,
      roundKind: 'boss',
      islandIdFor: (_) => widget.island.islandId,
      roundLessonId: questions.isEmpty ? '' : questions.first.lessonId,
      roundIslandId: widget.island.islandId,
      coins: _coinsEarned,
      correctFirstCount: correct,
    );
    ref.read(progressRefreshProvider.notifier).state++;
    ref.read(mascotMoodProvider.notifier).state =
        stars >= 2 ? MascotMood.excited : MascotMood.happy;
    if (!mounted) return;
    if (!passed) {
      // F5.4: boss chạy thoát — ở lại màn boss, hiện hai nút
      // «Làm lại»/«Ôn bài» (chữ chạy mất do BossArena hiện sẵn).
      setState(() => _showEscapeActions = true);
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultScreen(
          title: 'Thử thách: ${widget.meta.title}',
          correct: correct,
          total: questions.length,
          wrongQuestions: wrongQuestions,
          stars: stars,
          subtitle: stars >= 1
              ? 'Chúc mừng! Bé đã mở khóa đảo tiếp theo! 🎉'
              : 'Chưa đủ 6 câu đúng để mở đảo sau — thử lại nhé, cố lên!',
          elapsedText: _timeText,
          island: widget.island,
          meta: widget.meta,
          firstCompletion: firstCompletion,
          coinsEarned: _coinsEarned,
        ),
      ),
    );
  }

  /// F5.4 «Làm lại»: rút bộ câu boss mới (4 dễ + 6 vừa như cũ),
  /// reset toàn bộ trạng thái lượt. Kết quả lượt cũ đã ghi ở _finish
  /// nên không ghi trùng.
  Future<void> _retry() async {
    setState(() {
      _runId++;
      _questions = null;
      _index = 0;
      _results.clear();
      _combo = 0;
      _hits = 0;
      _lastCorrect = null;
      _answerSeq = 0;
      _bossFinished = BossFinish.none;
      _settled = false;
      _finishing = false;
      _showEscapeActions = false;
      _coinsEarned = 0;
      _coinFlyKey = 0;
      _elapsedSeconds = 0;
      _tracker = RoundTracker(allowRetry: false);
    });
    _timer?.cancel();
    await _loadBossQuestions();
  }

  @override
  Widget build(BuildContext context) {
    final questions = _questions;
    if (questions == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Thử thách đảo')),
        body: const Center(child: Text('Đảo này chưa có câu Thử thách.')),
      );
    }
    final q = questions[_index];
    final isLast = _index == questions.length - 1;
    return FocusLockGuard(
      locked: !_showEscapeActions,
      verifyPin: (pin) => ref.read(databaseProvider).verifyPin(pin),
      child: Scaffold(
        appBar: AppBar(
          title: Text('Thử thách ${_index + 1}/${questions.length}'),
          actions: const [
            Padding(
              padding: EdgeInsets.only(right: 16),
              child: Center(
                child: Icon(Icons.hourglass_bottom, size: 22),
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // F5: sân boss thanh máu ở đầu màn Thử thách.
              BossArena(
                key: ValueKey('boss-run-$_runId'),
                hits: _hits,
                total: questions.length,
                bossId: _scene?.bossSprite ?? 'crab',
                bossName: _scene?.bossName ?? 'Cua Càng Vàng',
                hue: _scene?.bossHue ?? 0,
                reduceEffects: ref.watch(reduceEffectsProvider),
                combo: _combo,
                lastCorrect: _lastCorrect,
                answerSeq: _answerSeq,
                finished: _bossFinished,
                mini: MediaQuery.of(context).viewInsets.bottom > 0,
              ),
              const SizedBox(height: 12),
              // F5.4: boss chạy thoát → hai nút «Làm lại»/«Ôn bài»
              // thay chỗ khu câu hỏi.
              if (_showEscapeActions)
                BossEscapeActions(
                  onRetry: _retry,
                  // «Ôn bài»: quay về màn đảo (QuizScreen được push từ
                  // IslandScreen nên pop là về đúng màn đảo).
                  onReview: () => Navigator.of(context).pop(),
                )
              else ...[
                QuestionPlayArea(
                  // Key theo lượt làm lại để sessionId rương combo
                  // (và trạng thái lượt) được tạo mới mỗi lượt.
                  key: ValueKey('qpa-run-$_runId'),
                  question: q,
                  totalQuestions: questions.length,
                  allowRetry: false,
                  isFinalQuestion: isFinalQuestion(_index, questions.length),
                  allowSkip: ref.watch(allowSkipProvider),
                  onSkip: () {
                    // Bỏ qua câu (công tắc phụ huynh): không ghi kết quả,
                    // sang câu tiếp hoặc kết thúc lượt như thường.
                    if (isLast) {
                      _finish();
                    } else {
                      setState(() {
                        _index++;
                        _settled = false;
                      });
                      _questionShown();
                    }
                  },
                  reduceEffects: ref.watch(reduceEffectsProvider),
                  coins: ref.watch(coinsProvider).maybeWhen(
                        data: (c) => c,
                        orElse: () => 0,
                      ),
                  coinFlyKey: _coinFlyKey,
                  onCombo: (combo) {
                    ref.read(soundServiceProvider).playCombo();
                    if (combo == 3 || combo == 5 || combo == 7) {
                      ref.read(hapticServiceProvider).fire(HapticEvent.combo);
                    }
                  },
                  onComboMilestone: (combo) {
                    if (combo == 8) {
                      fireMascotReaction(ref, MascotState.cheer);
                      ref.read(hapticServiceProvider).fire(HapticEvent.combo);
                    }
                  },
                  onComboChestTap: _claimComboChest,
                  onTapAnswer: () {
                    ref.read(soundServiceProvider).playTap();
                    ref.read(hapticServiceProvider).fire(HapticEvent.tap);
                  },
                  onAnswered: (correct, input) {
                    _tracker.answered(_index, correct);
                    setState(() {
                      _results[_index] = correct;
                      _lastCorrect = correct;
                      _answerSeq++;
                      if (correct) _hits++;
                    });
                    final sound = ref.read(soundServiceProvider);
                    final haptic = ref.read(hapticServiceProvider);
                    if (correct) {
                      _combo++;
                      sound.playCorrect(combo: _combo);
                      // F5: âm trúng đòn cùng lúc tiếng đúng; rung light
                      // qua HapticEvent.correct như cũ.
                      sound.playBossHit();
                      haptic.fire(HapticEvent.correct);
                      // F5: vừa đạt một mốc sao → âm star + rung light.
                      if (starsReached(_hits, questions.length) >
                          starsReached(_hits - 1, questions.length)) {
                        sound.playStar();
                        haptic.fire(HapticEvent.star);
                      }
                      ref.read(mascotMoodProvider.notifier).state =
                          MascotMood.happy;
                      fireMascotReaction(
                          ref,
                          (_combo == 3 || _combo == 5 || _combo == 7)
                              ? MascotState.cheer
                              : MascotState.happyHop);
                      _claimFirstCorrect(q);
                    } else {
                      _combo = 0;
                      sound.playWrong();
                      haptic.fire(HapticEvent.wrong);
                      ref.read(mascotMoodProvider.notifier).state =
                          MascotMood.think;
                      fireMascotReaction(ref, MascotState.thinkHold);
                    }
                  },
                  onSettled: () => setState(() => _settled = true),
                ),
                const SizedBox(height: 20),
                SizedBox(
                  height: 56,
                  child: ElevatedButton(
                    onPressed: (_settled && !_finishing)
                        ? () {
                            if (isLast) {
                              _finish();
                            } else {
                              setState(() {
                                _index++;
                                _settled = false;
                              });
                              _questionShown();
                            }
                          }
                        : null,
                    child: Text(
                      isLast ? 'Xem kết quả' : 'Câu tiếp theo',
                      style: const TextStyle(fontSize: 19),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
