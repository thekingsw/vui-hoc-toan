import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/su_dia_questions.dart';
import 'package:toan_lop_5/screens/su_dia_screen.dart';

void main() {
  test('Đảo Sử Địa đủ 40 câu, đáp án nằm trong phương án', () {
    final dia = suDiaQuestions('su_dia_dia_li');
    final su = suDiaQuestions('su_dia_lich_su');
    expect(dia.length, 20);
    expect(su.length, 20);
    for (final q in [...dia, ...su]) {
      expect(q.options!.length, 4, reason: q.id);
      expect(q.options!.toSet().length, 4, reason: q.id);
      expect(q.options, contains(q.answerRaw), reason: q.id);
      expect(q.prompt.length, lessThanOrEqualTo(600), reason: q.id);
    }
    // Câu 13 Địa lí: đất badan, không phải đất mặn.
    expect(dia[12].answerRaw, 'Đất badan.');
  });

  testWidgets('Màn Đảo Sử Địa render 2 chặng TEST', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(const MaterialApp(home: SuDiaScreen()));
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(find.text('ĐẢO SỬ ĐỊA'), findsOneWidget);
    expect(find.text('Chặng Địa lí Việt Nam'), findsOneWidget);
    expect(find.text('Chặng Lịch sử Việt Nam'), findsOneWidget);
  });
}
