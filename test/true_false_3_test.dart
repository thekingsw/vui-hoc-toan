import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/question_play_area.dart';
import 'package:toan_lop_5/models/question.dart';
import 'package:toan_lop_5/services/scoring.dart';
import 'package:toan_lop_5/services/validator.dart';
import 'package:toan_lop_5/services/variant_generator.dart';
import 'package:toan_lop_5/widgets/question_view.dart';

// Đợt mới 13/12/2026 — GĐ1: dạng Đ/S 3 ý (true_false_3), luật điểm
// lần đầu, thang độ khó 5 cấp.

Question _tf3({List<bool> answer = const [true, false, true]}) => Question(
      id: 'tf3_001',
      lessonId: 'bai_1',
      type: QuestionType.trueFalse3,
      difficulty: 4,
      prompt: 'Điền Đ hoặc S vào mỗi ý sau:',
      statements: const [
        'Số 0,5 bằng 1/2.',
        'Số 0,25 lớn hơn 0,3.',
        'Số 1,5 gấp 3 lần 0,5.',
      ],
      answerRaw: answer,
      hint: 'Đổi về phân số rồi so sánh.',
      explanation: 'Ý 1 đúng, ý 2 sai vì 0,25 < 0,3, ý 3 đúng.',
      tags: const ['so_thap_phan'],
    );

Question _mcq(String id, {int difficulty = 1}) => Question(
      id: id,
      lessonId: 'bai_1',
      type: QuestionType.mcq,
      difficulty: difficulty,
      prompt: '1 + 1 = ?',
      options: const ['1', '2', '3', '4'],
      answerRaw: '2',
    );

void main() {
  group('true_false_3 parsing', () {
    test('fromJson đọc statements + answer List<bool>', () {
      final q = Question.fromJson({
        'id': 'tf3_001',
        'lesson_id': 'bai_1',
        'type': 'true_false_3',
        'difficulty': 5,
        'prompt': 'Điền Đ hoặc S:',
        'statements': ['Ý một.', 'Ý hai.', 'Ý ba.'],
        'answer': [true, false, true],
        'tags': ['ti_so'],
      });
      expect(q.type, QuestionType.trueFalse3);
      expect(q.difficulty, 5);
      expect(q.statements, ['Ý một.', 'Ý hai.', 'Ý ba.']);
      expect(q.answerBools, [true, false, true]);
      expect(q.answerText, isNull);
      expect(q.answerDisplay, 'Ý 1: Đúng, Ý 2: Sai, Ý 3: Đúng');
    });

    test('answerBools null khi answer sai dạng', () {
      expect(_tf3(answer: const [true, false]).answerBools, isNull);
      final q = Question(
        id: 'x',
        lessonId: 'bai_1',
        type: QuestionType.trueFalse3,
        difficulty: 3,
        prompt: 'p',
        statements: const ['a', 'b', 'c'],
        answerRaw: const ['Đ', 'S', 'Đ'],
      );
      expect(q.answerBools, isNull);
      expect(checkAnswer(q, 'Đ|S|Đ'), isFalse);
    });
  });

  group('true_false_3 chấm all-or-nothing', () {
    test('đúng cả 3 mới đúng', () {
      final q = _tf3();
      expect(checkAnswer(q, 'Đ|S|Đ'), isTrue);
      // Sai đúng 1 ý là sai cả câu.
      expect(checkAnswer(q, 'Đ|S|S'), isFalse);
      expect(checkAnswer(q, 'S|S|Đ'), isFalse);
      expect(checkAnswer(q, 'Đ|Đ|Đ'), isFalse);
      expect(checkAnswer(q, 'S|Đ|S'), isFalse);
    });

    test('thiếu ý / thừa ý / rỗng đều sai', () {
      final q = _tf3();
      expect(checkAnswer(q, 'Đ|S'), isFalse);
      expect(checkAnswer(q, 'Đ|S|Đ|Đ'), isFalse);
      expect(checkAnswer(q, ''), isFalse);
    });
  });

  group('true_false_3 không sinh biến thể số', () {
    test('makeVariant trả null kể cả khi có calc', () {
      final q = Question(
        id: 'tf3_002',
        lessonId: 'bai_1',
        type: QuestionType.trueFalse3,
        difficulty: 3,
        prompt: 'Điền Đ hoặc S:',
        statements: const ['2 + 3 = 5.', '2 + 3 = 6.', '3 + 3 = 6.'],
        answerRaw: const [true, false, true],
        calc: '2+3',
      );
      for (var i = 0; i < 20; i++) {
        expect(makeVariant(q, random: Random(i)), isNull);
      }
      expect(withVariant(q, random: Random(1)).id, q.id);
    });
  });

  group('validator true_false_3 + độ khó 5 cấp', () {
    Map<String, dynamic> islandWith(Map<String, dynamic> question) => {
          'island_id': 'dao_test',
          'title': 'Đảo test',
          'order': 1,
          'lessons': [
            {'lesson_id': 'bai_1', 'kind': 'lesson', 'title': 'Bài 1'},
          ],
          'questions': [question],
        };

    Map<String, dynamic> tf3Json() => {
          'id': 'tf3_001',
          'lesson_id': 'bai_1',
          'type': 'true_false_3',
          'difficulty': 4,
          'prompt': 'Điền Đ hoặc S vào mỗi ý:',
          'statements': ['Ý một.', 'Ý hai.', 'Ý ba.'],
          'answer': [true, false, true],
        };

    test('câu true_false_3 hợp lệ, difficulty 4 và 5 đều qua', () {
      expect(validateIslandJson(islandWith(tf3Json())), isEmpty);
      final q5 = tf3Json()..['difficulty'] = 5;
      expect(validateIslandJson(islandWith(q5)), isEmpty);
    });

    test('statements thiếu ý hoặc answer không phải bool thì báo lỗi', () {
      final bad1 = tf3Json()..['statements'] = ['Ý một.', 'Ý hai.'];
      expect(validateIslandJson(islandWith(bad1)), isNotEmpty);
      final bad2 = tf3Json()..['answer'] = ['Đ', 'S', 'Đ'];
      expect(validateIslandJson(islandWith(bad2)), isNotEmpty);
      final bad3 = tf3Json()..['difficulty'] = 6;
      expect(validateIslandJson(islandWith(bad3)), isNotEmpty);
    });
  });

  group('luật điểm lần đầu (FirstAttemptResults)', () {
    test('chỉ lần đầu được ghi; thử lại đúng không ghi đè', () {
      final r = FirstAttemptResults();
      expect(r.record(0, false), isTrue); // lần đầu: sai
      expect(r.record(0, true), isFalse); // thử lại đúng: không tính
      expect(r[0], isFalse);
      expect(r.correctCount, 0);
      expect(r.record(1, true), isTrue);
      expect(r.correctCount, 1);
      expect(r.contains(2), isFalse);
    });
  });

  group('độ khó 4–5 không gãy chọn câu', () {
    test('difficultyLabel đủ 5 cấp', () {
      expect(difficultyLabel(1), 'Nhận biết');
      expect(difficultyLabel(2), 'Thông hiểu');
      expect(difficultyLabel(3), 'Vận dụng');
      expect(difficultyLabel(4), 'Vận dụng cao');
      expect(difficultyLabel(5), 'Thử thách');
    });

    test('selectQuizQuestions rút được câu cấp 4–5 ở nhóm khó', () {
      final pool = [
        for (var i = 0; i < 6; i++) _mcq('e$i', difficulty: 1),
        for (var i = 0; i < 8; i++) _mcq('m$i', difficulty: 2),
        for (var i = 0; i < 3; i++) _mcq('h$i', difficulty: 4),
        for (var i = 0; i < 3; i++) _mcq('x$i', difficulty: 5),
      ];
      final picked = selectQuizQuestions(pool, random: Random(7));
      expect(picked.length, 10);
      expect(picked.where((q) => q.difficulty >= 3).length, 3);
      expect(picked.map((q) => q.id).toSet().length, 10);
    });
  });

  group('QuestionView true_false_3', () {
    Widget harness({
      required void Function(bool, String) onAnswered,
      bool allowRetry = true,
    }) {
      return MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: QuestionView(
              question: _tf3(),
              allowRetry: allowRetry,
              onAnswered: onAnswered,
            ),
          ),
        ),
      );
    }

    testWidgets('chưa chọn đủ 3 ý thì nút Trả lời bị khóa',
        (tester) async {
      var answered = 0;
      await tester.pumpWidget(harness(onAnswered: (_, __) => answered++));
      final submit = find.widgetWithText(ElevatedButton, 'Trả lời');
      expect(tester.widget<ElevatedButton>(submit).onPressed, isNull);
      // Chọn 2 ý đầu vẫn chưa trả lời được.
      await tester.tap(find.widgetWithText(ElevatedButton, 'Đúng').first);
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sai').at(1));
      await tester.pump();
      expect(tester.widget<ElevatedButton>(submit).onPressed, isNull);
      expect(answered, 0);
    });

    testWidgets('chọn đúng cả 3 ý thì đúng + hiện dấu từng ý',
        (tester) async {
      bool? result;
      String? input;
      await tester.pumpWidget(harness(onAnswered: (ok, inp) {
        result = ok;
        input = inp;
      }));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Đúng').at(0));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sai').at(1));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Đúng').at(2));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Trả lời'));
      await tester.pump();
      expect(result, isTrue);
      expect(input, 'Đ|S|Đ');
      expect(find.byIcon(Icons.check_circle), findsNWidgets(3));
      expect(find.byIcon(Icons.cancel), findsNothing);
    });

    testWidgets('sai 1 ý: thử lại, sửa đúng vẫn qua câu',
        (tester) async {
      final results = <bool>[];
      await tester.pumpWidget(
          harness(onAnswered: (ok, _) => results.add(ok)));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Đúng').at(0));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Đúng').at(1));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Đúng').at(2));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Trả lời'));
      await tester.pump();
      expect(results, [false]);
      // Lần thử lại chưa lộ ý nào sai.
      expect(find.byIcon(Icons.cancel), findsNothing);
      await tester.tap(find.widgetWithText(OutlinedButton, 'Thử lại'));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Sai').at(1));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Trả lời'));
      await tester.pump();
      expect(results, [false, true]);
    });

    testWidgets('sai chốt: hiện dấu từng ý + đáp án đúng từng ý',
        (tester) async {
      await tester.pumpWidget(
          harness(onAnswered: (_, __) {}, allowRetry: false));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Đúng').at(0));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Đúng').at(1));
      await tester.tap(find.widgetWithText(ElevatedButton, 'Đúng').at(2));
      await tester.pump();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Trả lời'));
      await tester.pump();
      expect(find.byIcon(Icons.check_circle), findsNWidgets(2));
      expect(find.byIcon(Icons.cancel), findsOneWidget);
      expect(find.textContaining('Ý 1: Đúng, Ý 2: Sai, Ý 3: Đúng'),
          findsOneWidget);
    });
  });

  group('QuestionPlayArea combo chỉ tính đúng lần đầu', () {
    // Harness 3 câu mcq, bấm "Câu tiếp" để sang câu sau khi chốt.
    Widget harness() {
      return ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body:
                _ComboHarness(questions: [_mcq('c1'), _mcq('c2'), _mcq('c3')]),
          ),
        ),
      );
    }

    testWidgets('đúng ngay 3 câu liên tiếp thì combo ×3', (tester) async {
      await tester.pumpWidget(harness());
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.widgetWithText(ElevatedButton, '2'));
        await tester.pump();
        if (i < 2) {
          await tester.tap(find.widgetWithText(ElevatedButton, 'Câu tiếp'));
          await tester.pump();
        }
      }
      expect(find.textContaining('Combo ×3'), findsOneWidget);
    });

    testWidgets('sai rồi thử lại đúng không lên combo', (tester) async {
      await tester.pumpWidget(harness());
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.widgetWithText(ElevatedButton, '3')); // sai
        await tester.pump();
        await tester.tap(find.widgetWithText(ElevatedButton, '2')); // đúng
        await tester.pump();
        if (i < 2) {
          await tester.tap(find.widgetWithText(ElevatedButton, 'Câu tiếp'));
          await tester.pump();
        }
      }
      expect(find.textContaining('Combo'), findsNothing);
    });
  });
}

class _ComboHarness extends StatefulWidget {
  const _ComboHarness({required this.questions});
  final List<Question> questions;

  @override
  State<_ComboHarness> createState() => _ComboHarnessState();
}

class _ComboHarnessState extends State<_ComboHarness> {
  int _index = 0;
  bool _settled = false;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          QuestionPlayArea(
            question: widget.questions[_index],
            totalQuestions: widget.questions.length,
            allowRetry: true,
            reduceEffects: true,
            onAnswered: (_, __) {},
            onSettled: () => setState(() => _settled = true),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 56,
            child: ElevatedButton(
              onPressed: _settled && _index < widget.questions.length - 1
                  ? () => setState(() {
                        _index++;
                        _settled = false;
                      })
                  : null,
              child: const Text('Câu tiếp'),
            ),
          ),
        ],
      ),
    );
  }
}
