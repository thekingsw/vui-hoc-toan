import 'package:flutter/material.dart';

import '../game/question_play_area.dart';
import '../game/su_dia_questions.dart';
import '../models/question.dart';

/// Đảo Sử Địa (27/12/2026): 40 câu đề cương Lịch sử và Địa lí
/// lớp 5 học kì 1 anh gửi. Chế độ TEST: không ghi log đáp án,
/// không cộng xu/thành tích thật.
class SuDiaScreen extends StatelessWidget {
  const SuDiaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Đảo Sử Địa · TEST', style: TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.bold))),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFB3E5FC), Color(0xFFFFF3CD)],
          ),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('ĐẢO SỬ ĐỊA',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 34,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF065F5B))),
                const SizedBox(height: 6),
                const Text(
                    'Lịch sử và Địa lí lớp 5 · Học kì 1\n40 câu đề cương · TEST không tính xu / thành tích thật',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Nunito', fontSize: 16)),
                const SizedBox(height: 24),
                _StageCard(
                  emoji: 'ĐL',
                  title: 'Chặng Địa lí Việt Nam',
                  subtitle: '20 câu · vị trí, địa hình, khí hậu, sông ngòi, đất, biển đảo, dân cư',
                  color: const Color(0xFF00897B),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const SuDiaPlayScreen(
                          lessonId: 'su_dia_dia_li',
                          title: 'Địa lí Việt Nam'))),
                ),
                const SizedBox(height: 16),
                _StageCard(
                  emoji: 'LS',
                  title: 'Chặng Lịch sử Việt Nam',
                  subtitle: '20 câu · Văn Lang – Âu Lạc đến Triều Nguyễn',
                  color: const Color(0xFF8E5B00),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
                      builder: (_) => const SuDiaPlayScreen(
                          lessonId: 'su_dia_lich_su',
                          title: 'Lịch sử Việt Nam'))),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StageCard extends StatelessWidget {
  const _StageCard(
      {required this.emoji,
      required this.title,
      required this.subtitle,
      required this.color,
      required this.onTap});
  final String emoji;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: Colors.white.withOpacity(0.94),
        borderRadius: BorderRadius.circular(22),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(22),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(22),
                border: Border.all(color: color, width: 2)),
            child: Row(children: [
              CircleAvatar(radius: 28, backgroundColor: color, child: Text(emoji, style: const TextStyle(fontFamily: 'Baloo2', fontSize: 20, fontWeight: FontWeight.bold, color: Colors.white))),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text(title,
                        style: TextStyle(
                            fontFamily: 'Baloo2',
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: color)),
                    const SizedBox(height: 4),
                    Text(subtitle,
                        style: const TextStyle(
                            fontFamily: 'Nunito', fontSize: 15)),
                  ])),
              Text('>', style: TextStyle(fontSize: 44, fontWeight: FontWeight.bold, color: color)),
            ]),
          ),
        ),
      );
}

class SuDiaPlayScreen extends StatefulWidget {
  const SuDiaPlayScreen(
      {super.key, required this.lessonId, required this.title});
  final String lessonId;
  final String title;
  @override
  State<SuDiaPlayScreen> createState() => _SuDiaPlayScreenState();
}

class _SuDiaPlayScreenState extends State<SuDiaPlayScreen> {
  late final List<Question> _questions = suDiaQuestions(widget.lessonId);
  final Map<int, bool> _results = {};
  int _index = 0;
  bool _settled = false;
  bool _done = false;
  int get _correct => _results.values.where((v) => v).length;

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return Scaffold(
        appBar: AppBar(title: Text('${widget.title} · Kết quả TEST')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('★', textAlign: TextAlign.center, style: TextStyle(fontSize: 64, color: Color(0xFFFFC94D))),
                Text('Đúng $_correct/${_questions.length} câu',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 32,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                const Text(
                    'Chế độ TEST — không tính xu / thành tích thật',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontFamily: 'Nunito', fontSize: 16)),
                const SizedBox(height: 28),
                SizedBox(
                    height: 56,
                    child: ElevatedButton(
                        onPressed: () => setState(() {
                              _results.clear();
                              _index = 0;
                              _settled = false;
                              _done = false;
                            }),
                        child: const Text('Làm lại',
                            style: TextStyle(fontSize: 18)))),
                const SizedBox(height: 12),
                SizedBox(
                    height: 56,
                    child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Về Đảo Sử Địa',
                            style: TextStyle(fontSize: 18)))),
              ]),
        ),
      );
    }
    final isLast = _index == _questions.length - 1;
    return Scaffold(
      appBar: AppBar(
          title: Text(
              '${widget.title} · TEST · ${_index + 1}/${_questions.length}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
                color: const Color(0xFFFFF3CD),
                borderRadius: BorderRadius.circular(14),
                border:
                    Border.all(color: const Color(0xFFFFC94D), width: 1.5)),
            child: const Text(
                'CHẾ ĐỘ TEST — không tính xu / thành tích thật',
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 15,
                    fontWeight: FontWeight.bold)),
          ),
          const SizedBox(height: 12),
          QuestionPlayArea(
            question: _questions[_index],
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
        ]),
      ),
    );
  }
}
