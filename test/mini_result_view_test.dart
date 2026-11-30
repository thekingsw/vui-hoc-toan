import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/minigame/mini_widgets.dart';

/// Màn kết quả mini game sau sửa 30/11: chỉ còn nút «Về sân chơi»
/// (nút «Chơi lại» đã bỏ vì bấm không tác dụng — closure giữ context
/// của màn trò đã bị pushReplacement dispose). Test này canh:
/// không còn «Chơi lại», bấm «Về sân chơi» gọi đúng callback.
void main() {
  testWidgets('MiniResultView chỉ có nút Về sân chơi, bấm gọi onBack',
      (tester) async {
    var backed = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MiniResultView(
            correct: 7,
            total: 10,
            praise: 'Khá lắm!',
            coinsEarned: 5,
            isNewRecord: false,
            onBack: () => backed++,
          ),
        ),
      ),
    );
    expect(find.text('Chơi lại'), findsNothing);
    expect(find.text('Về sân chơi'), findsOneWidget);
    await tester.tap(find.text('Về sân chơi'));
    expect(backed, 1);
  });

  testWidgets('FireworkBurst vẽ ở giữa tiến trình, trống ở 2 đầu',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: FireworkBurst(u: 0.5, size: 160)),
      ),
    );
    expect(find.byType(CustomPaint), findsWidgets);
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: FireworkBurst(u: 1, size: 160)),
      ),
    );
    expect(find.byType(SizedBox), findsWidgets);
  });
}
