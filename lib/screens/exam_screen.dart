import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../game/focus_lock_guard.dart';
import '../game/question_play_area.dart';
import '../models/question.dart';
import '../game/mascot/mascot_controller.dart';
import '../providers/app_providers.dart';
import '../services/event_sync_service.dart';
import '../services/haptic_service.dart';
import '../services/scoring.dart';
import '../services/stats_event_logic.dart';
import 'result_screen.dart';

/// Màn Thi thử (Đợt B): rút 20 câu trộn từ mọi đảo đã có dữ liệu
/// (10 mức 1 + 10 mức 2), không cho thử lại, chấm thang 10.
/// Câu sai tự vào Hộp ôn lại qua logAnswer như các chế độ khác.
class ExamScreen extends ConsumerStatefulWidget {
  const ExamScreen({super.key});

  @override
  ConsumerState<ExamScreen> createState() => _ExamScreenState();
}

class _ExamScreenState extends ConsumerState<ExamScreen> {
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

  Future<void> _loadQuestions() async {
    final islands = await ref.read(islandsProvider.future);
    final pool = <Question>[
      for (final island in islands.values) ...island.questions,
    ];
    for (final island in islands.values) {
      for (final lesson in island.lessons) {
        _islandOfLesson[lesson.lessonId] = island.islandId;
      }
    }
    setState(() {
      _questions = selectQuizQuestions(pool, easyCount: 10, mediumCount: 10);
      _loading = false;
    });
    _tracker.questionShown(0);
  }

  Future<void> _finish() async {
    final questions = _questions!;
    final db = ref.read(databaseProvider);
    var correct = 0;
    final wrongQuestions = <Question>[];
    for (var i = 0; i < questions.length; i++) {
      // Câu bị bỏ qua bằng công tắc phụ huynh: không ghi log,
      // không tính sai.
      if (!_results.containsKey(i)) continue;
      final ok = _results[i] ?? false;
      if (ok) {
        correct++;
      } else {
        wrongQuestions.add(questions[i]);
      }
      await db.logAnswer(questions[i].id, ok, 'exam');
    }
    await checkBadges(ref);
    // Log thống kê lượt thi thử (không xu).
    await logRoundAndSync(
      db,
      tracker: _tracker,
      questions: questions,
      roundKind: 'exam',
      islandIdFor: (q) => _islandOfLesson[q.lessonId] ?? '',
      roundLessonId: '',
      roundIslandId: '',
      coins: 0,
      correctFirstCount: correct,
    );
    ref.read(progressRefreshProvider.notifier).state++;
    final score = examScore(correct, questions.length);
    ref.read(mascotMoodProvider.notifier).state =
        score >= 5 ? MascotMood.happy : MascotMood.neutral;
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ResultScreen(
          title: 'Thi thử',
          correct: correct,
          total: questions.length,
          wrongQuestions: wrongQuestions,
          stars: null,
          subtitle: 'Điểm của bé: ${score.toString().replaceAll('.', ',')} / 10'
              '${wrongQuestions.isEmpty ? ' — Xuất sắc! 🎉' : '. Câu sai đã được đưa vào hộp ôn lại nhé!'}',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _questions == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Thi thử')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    final questions = _questions!;
    if (questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Thi thử')),
        body: const Center(
          child: Text('Chưa có câu hỏi nào để thi thử.'),
        ),
      );
    }
    final q = questions[_index];
    final isLast = _index == questions.length - 1;
    return FocusLockGuard(
      verifyPin: (pin) => ref.read(databaseProvider).verifyPin(pin),
      child: Scaffold(
        appBar: AppBar(
          title: Text('Thi thử ${_index + 1}/${questions.length}'),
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
                    _tracker.questionShown(_index);
                  }
                },
                reduceEffects: ref.watch(reduceEffectsProvider),
                onCombo: (combo) {
                  ref.read(soundServiceProvider).playCombo();
                  if (combo == 3 || combo == 5 || combo == 7) {
                    ref.read(hapticServiceProvider).fire(HapticEvent.combo);
                  }
                },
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
                            _tracker.questionShown(_index);
                          }
                        }
                      : null,
                  child: Text(
                    isLast ? 'Nộp bài' : 'Câu tiếp theo',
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
