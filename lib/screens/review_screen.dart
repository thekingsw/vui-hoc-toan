import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../game/focus_lock_guard.dart';
import '../game/question_play_area.dart';
import '../models/question.dart';
import '../game/mascot/mascot_controller.dart';
import '../providers/app_providers.dart';
import '../services/event_sync_service.dart';
import '../services/haptic_service.dart';
import '../services/practice_flow_logic.dart';
import '../services/quest_logic.dart';
import '../services/review_logic.dart';
import '../services/stats_event_logic.dart';
import '../services/variant_generator.dart';
import 'result_screen.dart';

/// Màn Ôn lại (Đợt A — Học thông minh): rút các câu trong Hộp ôn
/// đã đến hạn theo lịch Leitner (1/3/7/14/30 ngày), tối đa 10 câu.
/// Không cho thử lại — đo đúng mức nhớ; đúng lên hộp, sai về hộp 1.
class ReviewScreen extends ConsumerStatefulWidget {
  const ReviewScreen({super.key});

  @override
  ConsumerState<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends ConsumerState<ReviewScreen> {
  List<Question>? _questions;
  int _index = 0;
  final Map<int, bool> _results = {};
  int _combo = 0;
  bool _settled = false;
  bool _loading = true;

  /// Theo dõi từng câu cho log thống kê + map bài → đảo của câu.
  final RoundTracker _tracker = RoundTracker(allowRetry: false);
  final Map<String, String> _islandOfLesson = {};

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
    ref.read(progressRefreshProvider.notifier).state++;
    return amount;
  }

  Future<void> _loadQuestions() async {
    final db = ref.read(databaseProvider);
    final entries = await db.reviewEntries();
    final due = pickDueReview(entries, DateTime.now().millisecondsSinceEpoch);
    final islands = await ref.read(islandsProvider.future);
    final byId = <String, Question>{
      for (final island in islands.values)
        for (final q in island.questions) q.id: q,
    };
    final reservesByIsland = {
      for (final island in islands.values)
        island.islandId: island.reserveQuestions,
    };
    final lastSeen = await db.reserveLastSeen();
    if (!mounted) return;
    for (final island in islands.values) {
      for (final lesson in island.lessons) {
        _islandOfLesson[lesson.lessonId] = island.islandId;
      }
    }
    setState(() {
      _questions = [
        for (final q in due.map((e) => byId[e.questionId]).whereType<Question>())
          questionForAttempt(
            q,
            repeated: true,
            reserves: reservesByIsland[_islandOfLesson[q.lessonId]] ?? const [],
            lastSeen: lastSeen,
          ),
      ];
      _loading = false;
    });
    _questionShown();
  }

  void _questionShown() {
    final questions = _questions!;
    if (questions.isEmpty) return;
    _tracker.questionShown(_index);
    final reserveId = questions[_index].reserveId;
    if (reserveId != null) {
      unawaited(ref.read(databaseProvider).recordQuestionExposure(
            reserveId,
            kind: 'reserve',
          ));
    }
  }

  Future<void> _finish() async {
    final questions = _questions!;
    final db = ref.read(databaseProvider);
    final quest = ref.read(questServiceProvider);
    var correct = 0;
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
      await db.logAnswer(
        questions[i].id,
        ok,
        'review',
        reserveId: questions[i].reserveId,
      );
      await quest.onAnswer(
        ok: ok,
        comboAfter: combo,
        skill: questions[i].tags.isEmpty ? null : questions[i].tags.first,
        mode: 'review',
      );
    }
    await checkBadges(ref);
    // Log thống kê lượt ôn lại (xu rương combo không gắn vào lượt
    // này nên coins = 0).
    await logRoundAndSync(
      db,
      tracker: _tracker,
      questions: questions,
      roundKind: 'review',
      islandIdFor: (q) => _islandOfLesson[q.lessonId] ?? '',
      roundLessonId: '',
      roundIslandId: '',
      coins: 0,
      correctFirstCount: correct,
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
          title: 'Ôn lại',
          correct: correct,
          total: questions.length,
          wrongQuestions: wrongQuestions,
          stars: null,
          subtitle: wrongQuestions.isEmpty
              ? 'Tuyệt vời! Các câu này đã nhớ chắc hơn rồi. 🎉'
              : 'Câu chưa nhớ sẽ được ôn lại vào ngày mai nhé!',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _questions == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ôn lại')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final questions = _questions!;
    if (questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Ôn lại')),
        body: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text(
              'Hôm nay không có câu nào cần ôn. Giỏi lắm! 🎉',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18),
            ),
          ),
        ),
      );
    }
    final q = questions[_index];
    final isLast = _index == questions.length - 1;
    // Ôn lại cũng là làm bài: khóa như Luyện tập/Thi thử/Thử
    // thách (anh nhắc 15/12 — trước đây màn này chưa khóa, bé
    // out ra mở máy tính được).
    return FocusLockGuard(
      verifyPin: (pin) => ref.read(databaseProvider).verifyPin(pin),
      child: Scaffold(
        appBar: AppBar(
          title: Text('Ôn lại ${_index + 1}/${questions.length}'),
        ),
        body: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              QuestionPlayArea(
                question: q,
                totalQuestions: questions.length,
                allowRetry: false,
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
                  setState(() => _results[_index] = correct);
                  final sound = ref.read(soundServiceProvider);
                  final haptic = ref.read(hapticServiceProvider);
                  if (correct) {
                    _combo++;
                    sound.playCorrect(combo: _combo);
                    haptic.fire(HapticEvent.correct);
                    ref.read(mascotMoodProvider.notifier).state =
                        MascotMood.happy;
                    fireMascotReaction(
                        ref,
                        (_combo == 3 || _combo == 5 || _combo == 7)
                            ? MascotState.cheer
                            : MascotState.happyHop);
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
