import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/models/question.dart';
import 'package:toan_lop_5/widgets/question_view.dart';

/// Câu nối cặp đường cong màu (anh góp ý 13/12/2026): bỏ số 1-2-3,
/// hộp tự giãn theo chữ không cắt dòng.
void main() {
  Question matchQ() => Question(
        id: 'match_test_001',
        lessonId: 'doc_viet_so_thap_phan',
        type: QuestionType.match,
        difficulty: 2,
        prompt: 'Nối mỗi số thập phân với cách đọc đúng của nó.',
        answerRaw: null,
        pairs: const [
          ['4,7', 'bốn phẩy bảy'],
          ['0,25', 'không phẩy hai mươi lăm'],
          ['12,08', 'mười hai phẩy không tám'],
        ],
        explanation: 'Đọc phần nguyên, rồi đọc phần thập phân.',
      );

  Widget harness({
    required void Function(bool, String) onAnswered,
    GlobalKey? boundaryKey,
  }) {
    final view = SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: QuestionView(
        question: matchQ(),
        allowRetry: true,
        onAnswered: onAnswered,
      ),
    );
    return MaterialApp(
      theme: ThemeData(fontFamily: 'Nunito'),
      home: Scaffold(
        backgroundColor: const Color(0xFFF4FBF7),
        body: boundaryKey == null
            ? view
            : RepaintBoundary(
                key: boundaryKey,
                child: ColoredBox(
                    color: const Color(0xFFF4FBF7), child: view),
              ),
      ),
    );
  }

  int lineCount(WidgetTester tester) {
    final paint = tester
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .where((p) => p.painter is MatchLinesPainter)
        .single;
    return (paint.painter as MatchLinesPainter).connections.length;
  }

  testWidgets('nối 1 cặp: có 1 đường nối, không còn số thứ tự',
      (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(harness(onAnswered: (_, __) {}));
    await tester.pump();
    expect(lineCount(tester), 0);
    await tester.tap(find.text('4,7'));
    await tester.pump();
    await tester.tap(find.text('bốn phẩy bảy'));
    await tester.pump();
    await tester.pump(); // khung đo vị trí hộp
    expect(lineCount(tester), 1);
    // Không còn huy hiệu số 1/2/3 như bản cũ.
    expect(find.text('1'), findsNothing);
    expect(find.text('2'), findsNothing);
    expect(find.text('3'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chữ dài cột phải không tràn/cắt, nối đủ 3 cặp chấm đúng',
      (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    bool? result;
    String? input;
    await tester.pumpWidget(harness(onAnswered: (ok, inp) {
      result = ok;
      input = inp;
    }));
    await tester.pump();
    expect(tester.takeException(), isNull);
    // Hộp chứa chữ dài phải cao hơn mức tối thiểu 56 (tự giãn).
    final longBox = tester.getSize(
      find.ancestor(
        of: find.text('mười hai phẩy không tám'),
        matching: find.byType(Material),
      ).first,
    );
    expect(longBox.height, greaterThan(56));

    await tester.tap(find.text('4,7'));
    await tester.pump();
    await tester.tap(find.text('bốn phẩy bảy'));
    await tester.pump();
    await tester.tap(find.text('0,25'));
    await tester.pump();
    await tester.tap(find.text('không phẩy hai mươi lăm'));
    await tester.pump();
    await tester.tap(find.text('12,08'));
    await tester.pump();
    await tester.tap(find.text('mười hai phẩy không tám'));
    await tester.pump();
    await tester.pump();
    expect(lineCount(tester), 3);
    expect(tester.takeException(), isNull);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Trả lời'));
    await tester.pump();
    expect(result, isTrue);
    expect(input, contains('4,7=bốn phẩy bảy'));
    expect(input, contains('12,08=mười hai phẩy không tám'));
  });

  testWidgets('chạm ô đã nối để tháo cặp rồi nối lại', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(harness(onAnswered: (_, __) {}));
    await tester.pump();
    // Nối sai: 4,7 với cách đọc của 0,25.
    await tester.tap(find.text('4,7'));
    await tester.pump();
    await tester.tap(find.text('không phẩy hai mươi lăm'));
    await tester.pump();
    await tester.pump();
    expect(lineCount(tester), 1);
    // Chạm lại ô phải đã nối -> tháo cặp.
    await tester.tap(find.text('không phẩy hai mươi lăm'));
    await tester.pump();
    await tester.pump();
    expect(lineCount(tester), 0);
    // Ô trái được chọn sẵn, chạm ô phải đúng là nối lại ngay.
    await tester.tap(find.text('bốn phẩy bảy'));
    await tester.pump();
    await tester.pump();
    expect(lineCount(tester), 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('chụp PNG xem trước câu nối cặp chữ dài', (tester) async {
    // Nạp font thật của app để ảnh xem trước đọc được.
    await tester.runAsync(() async {
      final loader = FontLoader('Nunito')
        ..addFont(rootBundle.load('assets/fonts/Nunito.ttf'));
      await loader.load();
    });
    tester.view.physicalSize = const Size(400, 760);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    final boundaryKey = GlobalKey();
    await tester.pumpWidget(
        harness(onAnswered: (_, __) {}, boundaryKey: boundaryKey));
    await tester.pump();
    // Nối đủ 3 cặp cho ảnh có đủ 3 đường màu.
    for (final (left, right) in [
      ('4,7', 'bốn phẩy bảy'),
      ('0,25', 'không phẩy hai mươi lăm'),
      ('12,08', 'mười hai phẩy không tám'),
    ]) {
      await tester.tap(find.text(left));
      await tester.pump();
      await tester.tap(find.text(right));
      await tester.pump();
    }
    await tester.pump();
    expect(lineCount(tester), 3);
    await tester.runAsync(() async {
      final boundary = boundaryKey.currentContext!.findRenderObject()
          as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: 2);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      final file = File('match_lines_preview.png');
      await file.writeAsBytes(bytes!.buffer.asUint8List());
    });
    expect(File('match_lines_preview.png').existsSync(), isTrue);
    expect(tester.takeException(), isNull);
  });
}
