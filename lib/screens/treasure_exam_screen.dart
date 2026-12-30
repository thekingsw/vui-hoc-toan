import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/question_play_area.dart';
import '../game/treasure_exam_logic.dart';
import '../game/treasure_logic.dart';
import '../game/treasure_test_questions.dart';
import '../models/question.dart';
import '../providers/app_providers.dart';
import '../services/treasure_schedule.dart';

/// Màn thi Đảo Kho Báu 15 câu, 35 phút. Chế độ TEST: câu giả,
/// thưởng giả lập. Thi thật: nhặt đề lũy kế từ kho bài của lớp
/// bé theo mốc phạm vi anh chốt, khóa 1 lần/đợt/hồ sơ, nộp xong
/// cộng xu + kim cương thật đúng một lần.
class TreasureExamScreen extends ConsumerStatefulWidget {
  const TreasureExamScreen({super.key, required this.schedule});

  final TreasureSchedule schedule;

  @override
  ConsumerState<TreasureExamScreen> createState() =>
      _TreasureExamScreenState();
}

class _TreasureExamScreenState extends ConsumerState<TreasureExamScreen> {
  List<Question> _questions = treasureTestQuestions();
  bool _loading = false;
  bool _alreadyDone = false;
  bool _recorded = false;
  List<String> _newMilestones = const [];
  String? _loadError;

  bool get _isTest => widget.schedule.testMode;

  String get _eventId => widget.schedule.eventId.isNotEmpty
      ? widget.schedule.eventId
      : 'kb-${widget.schedule.eventDate.year}-'
          '${widget.schedule.eventDate.month.toString().padLeft(2, '0')}'
          '-${widget.schedule.kind.name}';
  final Map<int, bool> _results = {};
  int _index = 0;
  bool _settled = false;
  bool _done = false;

  /// Đếm ngược 35 phút (anh chốt 30/12/2026), hết giờ tự nộp.
  int _secondsLeft = treasureExamMinutes * 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    if (!_isTest) _loadRealExam();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _done) return;
      setState(() {
        _secondsLeft--;
        if (_secondsLeft <= 0) {
          _secondsLeft = 0;
          _finish();
        }
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _loadRealExam() async {
    setState(() => _loading = true);
    try {
      final db = ref.read(databaseProvider);
      if (await db.hasTreasureEvent(_eventId)) {
        if (mounted) {
          setState(() {
            _alreadyDone = true;
            _loading = false;
          });
        }
        return;
      }
      final islands = await ref.read(islandsProvider.future);
      final profile = await ref.read(activeProfileProvider.future);
      final grade = profile?.grade ?? 5;
      final seen = <String>{
        ...await db.answeredQuestionIds(),
        ...await db.shownPracticeQuestionIds(),
      };
      final scopeLesson =
          widget.schedule.scopeToLessonByGrade[grade];
      if (scopeLesson == null) {
        if (mounted) {
          setState(() {
            _loading = false;
            _loadError =
                'Bố mẹ chưa chốt mốc phạm vi thi cho lớp $grade. '
                'Chốt xong trên Soạn bài rồi xuất bản là thi được nhé!';
          });
        }
        return;
      }
      final exam = buildTreasureExam(
        islands: islands,
        monthIndex: widget.schedule.monthIndex,
        scopeLessonId: scopeLesson,
        seenIds: seen,
        seed: _eventId.hashCode ^ db.activeProfileId,
      );
      if (!mounted) return;
      setState(() {
        _loading = false;
        if (exam.length < treasureQuestionCount) {
          _loadError =
              'Kho câu trong phạm vi chưa đủ 15 câu (mới có '
              '${exam.length}). Nhờ bố mẹ báo lại để bổ sung câu nhé!';
        } else {
          _questions = exam;
        }
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = 'Chưa tải được đề thi: $e';
        });
      }
    }
  }

  Future<void> _finish() async {
    _timer?.cancel();
    if (!_isTest && !_recorded) {
      _recorded = true;
      final schedule = widget.schedule;
      await ref.read(databaseProvider).recordTreasureEvent(
            eventId: _eventId,
            correct: _correct,
            coins: treasureRewardCoins(_correct, schedule.kind),
            diamonds: treasureRewardDiamonds(_correct, schedule.kind),
            outfit: treasureEarnsLimitedOutfit(_correct),
            outfitId: treasureOutfitId(schedule.eventDate),
          );
      final db = ref.read(databaseProvider);
      final stats = await db.treasureStats();
      _newMilestones = await db.grantTreasureMilestones(
        treasureMilestones(
          totalEvents: stats.events,
          perfectCount: stats.perfect,
          outfitCount: stats.outfits,
        ),
      );
      ref.invalidate(coinsProvider);
    }
    if (mounted) setState(() => _done = true);
  }

  String get _clock {
    final m = _secondsLeft ~/ 60;
    final sec = (_secondsLeft % 60).toString().padLeft(2, '0');
    return '$m:$sec';
  }

  int get _correct => _results.values.where((v) => v).length;

  /// Câu vàng: câu 5, 10, 15 đúng được gấp đôi xu thưởng.
  bool _isGolden(int i) => (i + 1) % 5 == 0;

  /// Combo đúng liên tiếp tính tới câu hiện tại.
  int get _combo {
    var streak = 0;
    for (var i = _index; i >= 0; i--) {
      if (_results[i] == true) {
        streak++;
      } else if (_results.containsKey(i)) {
        break;
      }
    }
    return streak;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
          body: Center(child: CircularProgressIndicator()));
    }
    if (_alreadyDone) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đảo Kho Báu')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('🏝️ Đợt này con đã thi rồi!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 26,
                      fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              const Text(
                  'Mỗi đợt Đảo Kho Báu chỉ thi một lần thôi. '
                  'Đợt sau thuyền lại đón con nhé!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 17)),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Về Đảo Kho Báu'),
              ),
            ],
          ),
        ),
      );
    }
    if (_loadError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Đảo Kho Báu')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(_loadError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17)),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Về Đảo Kho Báu'),
              ),
            ],
          ),
        ),
      );
    }
    if (_done) return _resultScreen(context);
    final q = _questions[_index];
    final isLast = _index == _questions.length - 1;
    return Scaffold(
      appBar: AppBar(
        title: Text(_isTest
            ? 'Đảo Kho Báu · TEST · ${_index + 1}/${_questions.length}'
            : 'Đảo Kho Báu · ${_index + 1}/${_questions.length}'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isTest) const _TestBanner(),
            const SizedBox(height: 8),
            Text('⏱ Còn $_clock / $treasureExamMinutes phút',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'Baloo2',
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: _secondsLeft <= 300
                        ? const Color(0xFFC62828)
                        : const Color(0xFF065F5B))),
            const SizedBox(height: 12),
            if (_isGolden(_index))
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [
                    Color(0xFFFFE9A8),
                    Color(0xFFFFC94D),
                  ]),
                  borderRadius: BorderRadius.circular(14),
                  border:
                      Border.all(color: const Color(0xFFB07A2A), width: 2),
                ),
                child: const Text(
                  '⭐ CÂU VÀNG — đúng câu này được gấp đôi xu!',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF6B3A00),
                  ),
                ),
              ),
            if (_combo >= 3)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  '🔥 Combo x$_combo — đúng liên tiếp $_combo câu!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontSize: 19,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFE65100),
                  ),
                ),
              ),
            const SizedBox(height: 12),
            QuestionPlayArea(
              question: q,
              totalQuestions: _questions.length,
              allowRetry: false,
              reduceEffects: false,
              isFinalQuestion: isLast,
              onAnswered: (correct, _) =>
                  setState(() => _results[_index] = correct),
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
                        }
                      }
                    : null,
                child: Text(
                    isLast
                        ? (_isTest ? 'Nộp bài TEST' : 'Nộp bài')
                        : 'Câu tiếp theo',
                    style: const TextStyle(fontSize: 19)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _resultScreen(BuildContext context) {
    final schedule = widget.schedule;
    final coins = treasureRewardCoins(_correct, schedule.kind);
    final outfit = treasureEarnsLimitedOutfit(_correct);
    // TEST: giả lập như đợt đầu tiên. Thi thật: mốc MỚI tự nhận
    // từ thống kê thật (đã ghi vào tủ khi nộp bài).
    final milestones = _isTest
        ? treasureMilestones(
            totalEvents: 1,
            perfectCount: _correct == treasureQuestionCount ? 1 : 0,
            outfitCount: outfit ? 1 : 0,
          )
        : _newMilestones;
    return Scaffold(
      appBar: AppBar(
          title: Text(_isTest
              ? 'Kết quả Đảo Kho Báu · TEST'
              : 'Kết quả Đảo Kho Báu')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_isTest) const _TestBanner(),
            const SizedBox(height: 16),
            Image.asset('assets/images/treasure_badge.webp',
                height: 140, fit: BoxFit.contain),
            const SizedBox(height: 8),
            Text('Đúng $_correct/${_questions.length} câu',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontSize: 30,
                    fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            _RewardRow(
              icon: Icons.monetization_on,
              text: _isTest
                  ? 'Xu giả lập: +$coins xu — không cộng vào ví thật'
                  : 'Xu thưởng: +$coins xu (${schedule.kind == TreasureKind.term ? 'thi kỳ' : 'thi tháng'}) đã cộng vào ví của con',
            ),
            _RewardRow(
              icon: Icons.diamond,
              text: _isTest
                  ? 'Kim cương giả lập: +${treasureRewardDiamonds(_correct, schedule.kind)} viên'
                  : 'Kim cương: +${treasureRewardDiamonds(_correct, schedule.kind)} viên — đổi vật phẩm ở cửa hàng Đảo Kho Báu',
            ),
            _RewardRow(
              icon: Icons.checkroom,
              text: outfit
                  ? (_isTest
                      ? 'Bộ đồ limited giả lập: ${treasureOutfitId(schedule.eventDate)}'
                      : 'Con đạt bộ đồ limited ${treasureOutfitId(schedule.eventDate)} — đã vào tủ kho báu của con!')
                  : 'Chưa đạt bộ đồ limited (cần đúng từ 8/15)',
            ),
            _RewardRow(
              icon: Icons.military_tech,
              text: milestones.isEmpty
                  ? 'Thành tích: chưa đạt mốc mới'
                  : 'Thành tích mới: ${milestones.map(treasureMilestoneName).join(', ')} — đã vào tủ kho báu của con',
            ),
            const SizedBox(height: 24),
            if (_isTest)
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: () => setState(() {
                  _results.clear();
                  _index = 0;
                  _settled = false;
                  _done = false;
                    _secondsLeft = treasureExamMinutes * 60;
                  }),
                  child: const Text('Làm lại bài TEST',
                      style: TextStyle(fontSize: 18)),
                ),
              ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: OutlinedButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Về Đảo Kho Báu',
                    style: TextStyle(fontSize: 18)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TestBanner extends StatelessWidget {
  const _TestBanner();

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3CD),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFFFC94D), width: 1.5),
        ),
        child: const Text(
          '🧪 CHẾ ĐỘ TEST — câu hỏi giả, không tính xu / bộ đồ / thành tích thật',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontFamily: 'Nunito', fontSize: 15, fontWeight: FontWeight.bold),
        ),
      );
}

class _RewardRow extends StatelessWidget {
  const _RewardRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 26, color: const Color(0xFF065F5B)),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 17))),
          ],
        ),
      );
}
