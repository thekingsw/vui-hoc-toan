import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/question_play_area.dart';
import '../game/shop/rewards.dart';
import '../game/su_dia_questions.dart';
import '../models/question.dart';
import '../providers/app_providers.dart';

/// Đảo Sử Địa — event ôn thi (anh chốt 27/12/2026): map riêng 1 vùng
/// biển với 2 đảo Lịch sử và Địa lí, mỗi đảo 1 môn, chỉ câu hỏi
/// không lý thuyết, làm lại được, đúng được xu như luyện tập Toán
/// (3 xu/câu đúng lần đầu qua reward_log chống farm).
class SuDiaScreen extends StatelessWidget {
  const SuDiaScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
          title: const Text('Đảo Sử Địa · Ôn thi',
              style:
                  TextStyle(fontFamily: 'Nunito', fontWeight: FontWeight.bold))),
      body: LayoutBuilder(builder: (context, c) {
        return Stack(children: [
          Positioned.fill(child: CustomPaint(painter: _SeaPainter())),
          SafeArea(
            child: Column(children: [
              const SizedBox(height: 14),
              const Text('ĐẢO SỬ ĐỊA',
                  style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 34,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF065F5B),
                      shadows: [Shadow(color: Colors.white, blurRadius: 8)])),
              const Text('Ôn thi Lịch sử và Địa lí lớp 5 · Học kì 1',
                  style: TextStyle(
                      fontFamily: 'Nunito',
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF065F5B))),
              Expanded(
                child: Stack(children: [
                  _Island(
                    left: c.maxWidth * 0.04,
                    top: c.maxHeight * 0.10,
                    size: c.maxWidth * 0.44,
                    label: 'Đảo Địa lí',
                    sub: '20 câu',
                    color: const Color(0xFF00897B),
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const SuDiaPlayScreen(
                                lessonId: 'su_dia_dia_li',
                                title: 'Đảo Địa lí'))),
                  ),
                  _Island(
                    right: c.maxWidth * 0.04,
                    top: c.maxHeight * 0.46,
                    size: c.maxWidth * 0.44,
                    label: 'Đảo Lịch sử',
                    sub: '20 câu',
                    color: const Color(0xFF8E5B00),
                    onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                            builder: (_) => const SuDiaPlayScreen(
                                lessonId: 'su_dia_lich_su',
                                title: 'Đảo Lịch sử'))),
                  ),
                ]),
              ),
              const Padding(
                padding: EdgeInsets.only(bottom: 16),
                child: Text('Chạm vào đảo để làm bài · làm lại được nhiều lần',
                    style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF065F5B))),
              ),
            ]),
          ),
        ]);
      }),
    );
  }
}

class _Island extends StatelessWidget {
  const _Island(
      {this.left,
      this.right,
      required this.top,
      required this.size,
      required this.label,
      required this.sub,
      required this.color,
      required this.onTap});
  final double? left;
  final double? right;
  final double top;
  final double size;
  final String label;
  final String sub;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      left: left,
      right: right,
      top: top,
      width: size,
      height: size * 0.82,
      child: GestureDetector(
        onTap: onTap,
        child: Stack(alignment: Alignment.center, children: [
          CustomPaint(
              size: Size(size, size * 0.82), painter: _IslandPainter(color)),
          Column(mainAxisSize: MainAxisSize.min, children: [
            const SizedBox(height: 26),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.94),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: color, width: 2)),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(label,
                    style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: color)),
                Text(sub,
                    style: const TextStyle(
                        fontFamily: 'Nunito', fontSize: 13)),
              ]),
            ),
          ]),
        ]),
      ),
    );
  }
}

class _SeaPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final sea = Paint()
      ..shader = const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Color(0xFF7ED6E8), Color(0xFF1E9BB8), Color(0xFF0B6E8C)])
          .createShader(Offset.zero & size);
    canvas.drawRect(Offset.zero & size, sea);
    final wave = Paint()
      ..color = Colors.white.withOpacity(0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.5
      ..strokeCap = StrokeCap.round;
    final rnd = Random(7);
    for (var i = 0; i < 42; i++) {
      final x = rnd.nextDouble() * size.width;
      final y = rnd.nextDouble() * size.height;
      final w = 18 + rnd.nextDouble() * 26;
      final p = Path()
        ..moveTo(x, y)
        ..quadraticBezierTo(x + w / 2, y - 6, x + w, y);
      canvas.drawPath(p, wave);
    }
    // Thuyền nhỏ nối 2 đảo.
    final boat = Offset(size.width * 0.52, size.height * 0.52);
    final hull = Paint()..color = const Color(0xFF8D5A2B);
    canvas.drawPath(
        Path()
          ..moveTo(boat.dx - 26, boat.dy)
          ..lineTo(boat.dx + 26, boat.dy)
          ..lineTo(boat.dx + 16, boat.dy + 14)
          ..lineTo(boat.dx - 16, boat.dy + 14)
          ..close(),
        hull);
    final sail = Paint()..color = Colors.white;
    canvas.drawPath(
        Path()
          ..moveTo(boat.dx, boat.dy - 34)
          ..lineTo(boat.dx, boat.dy - 2)
          ..lineTo(boat.dx + 20, boat.dy - 2)
          ..close(),
        sail);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _IslandPainter extends CustomPainter {
  _IslandPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2, cy = size.height * 0.58;
    // Bọt sóng quanh chân đảo.
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(cx, cy + size.height * 0.16),
            width: size.width * 0.98,
            height: size.height * 0.34),
        Paint()..color = Colors.white.withOpacity(0.55));
    // Bãi cát.
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(cx, cy + size.height * 0.10),
            width: size.width * 0.90,
            height: size.height * 0.42),
        Paint()..color = const Color(0xFFF6D98B));
    // Đồi cỏ.
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(cx, cy),
            width: size.width * 0.72,
            height: size.height * 0.52),
        Paint()..color = const Color(0xFF58B368));
    canvas.drawOval(
        Rect.fromCenter(
            center: Offset(cx - size.width * 0.08, cy - size.height * 0.10),
            width: size.width * 0.46,
            height: size.height * 0.34),
        Paint()..color = const Color(0xFF7CCB7F));
    // Cây.
    final trunk = Paint()..color = const Color(0xFF8D5A2B);
    for (final dx in [-0.26, 0.24]) {
      final tx = cx + size.width * dx;
      final ty = cy - size.height * 0.08;
      canvas.drawRect(Rect.fromLTWH(tx - 3, ty, 6, 22), trunk);
      canvas.drawCircle(Offset(tx, ty - 8), 15, Paint()..color = color);
      canvas.drawCircle(
          Offset(tx - 11, ty), 10, Paint()..color = color.withOpacity(0.8));
      canvas.drawCircle(
          Offset(tx + 11, ty), 10, Paint()..color = color.withOpacity(0.8));
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class SuDiaPlayScreen extends ConsumerStatefulWidget {
  const SuDiaPlayScreen(
      {super.key, required this.lessonId, required this.title});
  final String lessonId;
  final String title;
  @override
  ConsumerState<SuDiaPlayScreen> createState() => _SuDiaPlayScreenState();
}

class _SuDiaPlayScreenState extends ConsumerState<SuDiaPlayScreen> {
  late List<Question> _questions;
  final Map<int, bool> _results = {};
  int _index = 0;
  bool _settled = false;
  bool _done = false;
  int _coinsEarned = 0;
  int get _correct => _results.values.where((v) => v).length;

  @override
  void initState() {
    super.initState();
    _questions = suDiaQuestions(widget.lessonId)..shuffle();
  }

  Future<void> _claimCoin(Question q) async {
    final db = ref.read(databaseProvider);
    final claimed =
        await db.claimReward(questionRewardKey(q.id), coinFirstCorrect);
    if (claimed && mounted) {
      setState(() => _coinsEarned += coinFirstCorrect);
      ref.read(progressRefreshProvider.notifier).state++;
    }
  }

  void _restart() => setState(() {
        _questions = suDiaQuestions(widget.lessonId)..shuffle();
        _results.clear();
        _index = 0;
        _settled = false;
        _done = false;
        _coinsEarned = 0;
      });

  @override
  Widget build(BuildContext context) {
    if (_done) {
      return Scaffold(
        appBar: AppBar(title: Text('${widget.title} · Kết quả')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('★',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 64, color: Color(0xFFFFC94D))),
                Text('Đúng $_correct/${_questions.length} câu',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 32,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 10),
                Text(
                    _coinsEarned > 0
                        ? 'Nhận $_coinsEarned xu'
                        : 'Làm lại để ôn chắc hơn nhé',
                    textAlign: TextAlign.center,
                    style:
                        const TextStyle(fontFamily: 'Nunito', fontSize: 17)),
                const SizedBox(height: 28),
                SizedBox(
                    height: 56,
                    child: ElevatedButton(
                        onPressed: _restart,
                        child: const Text('Làm lại',
                            style: TextStyle(fontSize: 18)))),
                const SizedBox(height: 12),
                SizedBox(
                    height: 56,
                    child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('Về bản đồ Sử Địa',
                            style: TextStyle(fontSize: 18)))),
              ]),
        ),
      );
    }
    final isLast = _index == _questions.length - 1;
    return Scaffold(
      appBar: AppBar(
          title:
              Text('${widget.title} · ${_index + 1}/${_questions.length}')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          QuestionPlayArea(
            key: ValueKey(_questions[_index].id),
            question: _questions[_index],
            totalQuestions: _questions.length,
            allowRetry: false,
            reduceEffects: false,
            isFinalQuestion: isLast,
            onAnswered: (correct, _) {
              setState(() => _results[_index] = correct);
              if (correct) _claimCoin(_questions[_index]);
            },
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
              child: Text(isLast ? 'Nộp bài' : 'Câu tiếp theo',
                  style: const TextStyle(fontSize: 19)),
            ),
          ),
        ]),
      ),
    );
  }
}
