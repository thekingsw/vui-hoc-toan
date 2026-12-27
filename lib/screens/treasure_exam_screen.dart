import 'package:flutter/material.dart';

import '../game/question_play_area.dart';
import '../game/treasure_logic.dart';
import '../game/treasure_test_questions.dart';
import '../models/question.dart';
import '../services/treasure_schedule.dart';

/// Màn thi Đảo Kho Báu 15 câu. Hiện chạy chế độ TEST: câu giả,
/// không ghi log đáp án, không cộng xu/bộ đồ/thành tích thật —
/// màn kết quả chỉ GIẢ LẬP phần thưởng để anh test luồng.
/// Đề thật + ghi thưởng thật nối khi soạn xong đề thi.
class TreasureExamScreen extends StatefulWidget {
  const TreasureExamScreen({super.key, required this.schedule});

  final TreasureSchedule schedule;

  @override
  State<TreasureExamScreen> createState() => _TreasureExamScreenState();
}

class _TreasureExamScreenState extends State<TreasureExamScreen> {
  final List<Question> _questions = treasureTestQuestions();
  final Map<int, bool> _results = {};
  int _index = 0;
  bool _settled = false;
  bool _done = false;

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
    if (_done) return _resultScreen(context);
    final q = _questions[_index];
    final isLast = _index == _questions.length - 1;
    return Scaffold(
      appBar: AppBar(
        title: Text(
            'Đảo Kho Báu · TEST · ${_index + 1}/${_questions.length}'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _TestBanner(),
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
                    ? () => setState(() {
                          if (isLast) {
                            _done = true;
                          } else {
                            _index++;
                            _settled = false;
                          }
                        })
                    : null,
                child: Text(isLast ? 'Nộp bài TEST' : 'Câu tiếp theo',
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
    // Giả lập mốc thành tích như thể đây là đợt đầu tiên.
    final milestones = treasureMilestones(
      totalEvents: 1,
      perfectCount: _correct == treasureQuestionCount ? 1 : 0,
      outfitCount: outfit ? 1 : 0,
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Kết quả Đảo Kho Báu · TEST')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _TestBanner(),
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
              text:
                  'Xu giả lập: +$coins xu (${schedule.kind == TreasureKind.term ? 'thi kỳ' : 'thi tháng'}) — không cộng vào ví thật',
            ),
            _RewardRow(
              icon: Icons.diamond,
              text:
                  'Kim cương giả lập: +${treasureRewardDiamonds(_correct, schedule.kind)} viên — tích lũy đổi vật phẩm ở cửa hàng Đảo Kho Báu',
            ),
            _RewardRow(
              icon: Icons.checkroom,
              text: outfit
                  ? 'Bộ đồ limited giả lập: ${treasureOutfitId(schedule.eventDate)} — chưa nhận thật'
                  : 'Chưa đạt bộ đồ limited (cần đúng từ 8/15) — giả lập',
            ),
            _RewardRow(
              icon: Icons.military_tech,
              text: milestones.isEmpty
                  ? 'Thành tích giả lập: chưa đạt mốc nào'
                  : 'Thành tích giả lập: ${milestones.join(', ')} — không tính thật',
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 56,
              child: ElevatedButton(
                onPressed: () => setState(() {
                  _results.clear();
                  _index = 0;
                  _settled = false;
                  _done = false;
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
