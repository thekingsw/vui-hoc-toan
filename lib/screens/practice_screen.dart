import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/island_catalog.dart';
import '../game/focus_lock_guard.dart';
import '../game/question_play_area.dart';
import '../game/shop/rewards.dart';
import '../models/question.dart';
import '../game/mascot/mascot_controller.dart';
import '../providers/app_providers.dart';
import '../services/ceiling_logic.dart';
import '../services/event_sync_service.dart';
import '../services/haptic_service.dart';
import '../services/practice_flow_logic.dart';
import '../services/quest_logic.dart';
import '../services/stats_event_logic.dart';
import '../services/scoring.dart';
import '../services/variant_generator.dart';
import 'result_screen.dart';

/// Luyện tập theo bài học: 10 câu từ kho 20 câu của bài
/// (ưu tiên câu từng sai, rồi câu chưa làm).
/// Sai: hiện gợi ý -> thử lại 1 lần -> hiện lời giải.
/// Xong 1 lượt: bài học được tính là hoàn thành.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({
    super.key,
    required this.island,
    required this.lesson,
    required this.meta,
  });

  final IslandData island;
  final Lesson lesson;
  final IslandMeta meta;

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  List<Question>? _questions;
  int _index = 0;

  /// Kết quả tính điểm: chỉ lần trả lời đầu tiên của mỗi câu
  /// (luật 13/12/2026); thử lại sau khi sai không ghi đè, không xu.
  final FirstAttemptResults _results = FirstAttemptResults();

  /// Theo dõi từng câu cho log thống kê (lần đầu, số lần bấm,
  /// gợi ý, thời gian) — đồng bộ Soạn bài khi kết thúc lượt.
  final RoundTracker _tracker = RoundTracker(allowRetry: true);
  int _combo = 0;
  bool _settled = false;
  bool _loading = true;
  int _coinsEarned = 0;
  int _coinFlyKey = 0;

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
    _loadQuestions();
  }

  @override
  void dispose() {
    ref.read(soundServiceProvider).resumeAmbience();
    super.dispose();
  }

  Future<void> _loadQuestions() async {
    final db = ref.read(databaseProvider);
    final answered = await db.answeredQuestionIds();
    final wrong = await db.wrongQuestionIds();
    final ceilings = await db.skillCeilings();
    final profile = await db.profileById(db.activeProfileId);
    final lastRound = await db.lastPracticeRoundIds(widget.lesson.lessonId);
    final pool = widget.island.questionsForLesson(widget.lesson.lessonId);
    final lastSeen = await db.reserveLastSeen();
    final shown = await db.shownPracticeQuestionIds();
    final picked = arrangePracticeOrder(
      selectPracticeByCeiling(
        pool,
        answered,
        wrong,
        grade: profile?.grade ?? widget.meta.grade,
        ceilings: ceilings,
        lastRoundIds: lastRound,
      ),
      answeredIds: answered,
      wrongIds: wrong,
    );
    if (!mounted) return;
    setState(() {
      _questions = [
        for (final q in picked)
          questionForAttempt(
            q,
            repeated: answered.contains(q.id) ||
                lastRound.contains(q.id) ||
                shown.contains(q.id),
            reserves: widget.island.reserveQuestions,
            lastSeen: lastSeen,
          ),
      ];
      _loading = false;
    });
    _questionShown();
  }

  /// Mở rương bất ngờ ở combo 5: nhận 3–5 xu, 1 lần/lượt
  /// (khóa duy nhất theo sessionId của QuestionPlayArea), tối đa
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

  void _questionShown() {
    final questions = _questions!;
    if (questions.isEmpty) return;
    _tracker.questionShown(_index);
    final q = questions[_index];
    unawaited(ref.read(databaseProvider).recordQuestionExposure(
          q.reserveId ?? q.id,
          kind: q.reserveId == null ? 'practice' : 'reserve',
        ));
  }

  Future<void> _finish() async {
    final questions = _questions!;
    final db = ref.read(databaseProvider);
    final quest = ref.read(questServiceProvider);
    int correct = 0;
    var combo = 0;
    final wrongQuestions = <Question>[];
    for (var i = 0; i < questions.length; i++) {
      // Câu bị bỏ qua bằng công tắc phụ huynh: không ghi log,
      // không tính sai, không đụng combo/nhiệm vụ.
      if (!_results.contains(i)) continue;
      final ok = _results[i] ?? false;
      if (ok) {
        correct++;
        combo++;
      } else {
        wrongQuestions.add(questions[i]);
        combo = 0;
      }
      await db.logAnswer(
        questions[i].id,
        ok,
        'practice',
        reserveId: questions[i].reserveId,
      );
      await quest.onAnswer(
        ok: ok,
        comboAfter: combo,
        skill: questions[i].tags.isEmpty ? null : questions[i].tags.first,
        mode: 'practice',
      );
    }
    await quest.onPracticeDone();
    await db.markPracticeDone(widget.island.islandId, widget.lesson.lessonId);
    // Xu xong 1 lượt Luyện tập: chỉ khi đúng ≥ 6/10, tối đa 3 lượt
    // có xu mỗi ngày cho mỗi bài và tối đa 6 lượt có xu mỗi ngày
    // tính mọi bài (chống farm xu).
    final date = todayString(DateTime.now());
    final claimedToday =
        await db.countRewards(practiceDayPrefix(widget.lesson.lessonId, date));
    final claimedTotalToday =
        await db.countRewardsLike(practiceDayPattern(date));
    if (canClaimPracticeCoin(
      correct: correct,
      total: questions.length,
      claimedToday: claimedToday,
      claimedTotalToday: claimedTotalToday,
    )) {
      final practiceClaimed = await db.claimReward(
        practiceRewardKeyForDay(widget.lesson.lessonId, date, claimedToday),
        coinPracticeDone,
      );
      if (practiceClaimed) _coinsEarned += coinPracticeDone;
    }
    await checkBadges(ref);
    // Log thống kê + xét nâng/hạ trần kỹ năng + nhớ câu lượt này
    // để lượt sau tránh lặp (GĐ2 đợt mới).
    await db.saveLastPracticeRound(widget.lesson.lessonId, [
      for (var i = 0; i < questions.length; i++)
        if (_tracker.has(i)) questions[i].id,
    ]);
    await logRoundAndSync(
      db,
      tracker: _tracker,
      questions: questions,
      roundKind: 'practice',
      islandIdFor: (_) => widget.island.islandId,
      roundLessonId: widget.lesson.lessonId,
      roundIslandId: widget.island.islandId,
      coins: _coinsEarned,
      correctFirstCount: correct,
      updateCeilings: true,
    );
    ref.read(progressRefreshProvider.notifier).state++;
    ref.read(mascotMoodProvider.notifier).state =
        correct >= questions.length * 0.6
            ? MascotMood.happy
            : MascotMood.neutral;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultScreen(
          title: 'Luyện tập: ${widget.lesson.title}',
          correct: correct,
          total: questions.length,
          wrongQuestions: wrongQuestions,
          stars: null,
          subtitle: 'Bài học đã được tính là hoàn thành! 🎉',
          island: widget.island,
          lesson: widget.lesson,
          meta: widget.meta,
          coinsEarned: _coinsEarned,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _questions == null) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.lesson.title)),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final questions = _questions!;
    if (questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.lesson.title)),
        body: const Center(
          child: Text('Bài này chưa có câu hỏi.'),
        ),
      );
    }
    final q = questions[_index];
    final isLast = _index == questions.length - 1;
    return FocusLockGuard(
      verifyPin: (pin) => ref.read(databaseProvider).verifyPin(pin),
      child: Scaffold(
        appBar: AppBar(
          title: Text('Luyện tập ${_index + 1}/${questions.length}'),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              QuestionPlayArea(
                question: q,
                totalQuestions: questions.length,
                allowRetry: true,
                allowSkip: ref.watch(allowSkipProvider),
                onSkip: () {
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
                  // Mốc 8: linh vật ăn mừng lớn.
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
                  // Chỉ lần trả lời đầu tiên mới tính điểm/combo/xu;
                  // đúng ở lần thử lại vẫn khen nhưng không thêm gì.
                  final firstAttempt = _results.record(_index, correct);
                  setState(() {});
                  final sound = ref.read(soundServiceProvider);
                  final haptic = ref.read(hapticServiceProvider);
                  if (correct) {
                    if (firstAttempt) _combo++;
                    sound.playCorrect(combo: _combo);
                    haptic.fire(HapticEvent.correct);
                    ref.read(mascotMoodProvider.notifier).state =
                        MascotMood.happy;
                    fireMascotReaction(
                        ref,
                        (firstAttempt &&
                                (_combo == 3 || _combo == 5 || _combo == 7))
                            ? MascotState.cheer
                            : MascotState.happyHop);
                    if (firstAttempt) _claimFirstCorrect(q);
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
                  onPressed: _settled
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
          ),
        ),
      ),
    );
  }
}
