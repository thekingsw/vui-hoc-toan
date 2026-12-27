import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/treasure_logic.dart';
import 'package:toan_lop_5/game/treasure_test_questions.dart';
import 'package:toan_lop_5/screens/treasure_exam_screen.dart';
import 'package:toan_lop_5/services/treasure_schedule.dart';

void main() {
  test('15 câu giả TEST, đáp án nằm trong phương án', () {
    final qs = treasureTestQuestions();
    expect(qs.length, treasureQuestionCount);
    for (final q in qs) {
      expect(q.id, startsWith('treasure-test-'));
      expect(q.prompt, contains('[TEST]'));
      expect(q.options, contains(q.answerText));
    }
  });

  test('lịch từ Soạn bài parse đúng, mặc định TEST', () {
    final s = TreasureSchedule.fromJson({
      'event_date': '2026-12-31',
      'kind': 'term',
      'test_mode': true,
      'title': 'Thi kỳ',
    })!;
    expect(s.kind, TreasureKind.term);
    expect(s.testMode, isTrue);
    expect(s.daysUntil(DateTime(2026, 12, 27)), 4);
    expect(TreasureSchedule.fallback(DateTime(2026, 12, 27)).eventDate,
        DateTime(2026, 12, 31));
  });

  testWidgets('màn thi TEST hiện banner không tính thành tích',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(ProviderScope(child: MaterialApp(
      home: TreasureExamScreen(
          schedule: TreasureSchedule.fallback(DateTime(2026, 12, 27))),
    )));
    await tester.pump();
    expect(find.textContaining('CHẾ ĐỘ TEST'), findsOneWidget);
    expect(find.textContaining('1/15'), findsOneWidget);
  });
}
