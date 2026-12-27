import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/screens/treasure_island_screen.dart';

void main() {
  testWidgets('TreasureIsland xanh ngoc render', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.runAsync(() async {
      for (final f in ['Nunito', 'Baloo2']) {
        final loader = FontLoader(f)
          ..addFont(rootBundle.load('assets/fonts/$f.ttf'));
        await loader.load();
      }
    });
    await tester.pumpWidget(
      const MaterialApp(home: TreasureIslandScreen(fetchSchedule: false)),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    // Qua hết lớp sương mù 1,6s.
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
    expect(find.text('ĐẢO KHO BÁU'), findsOneWidget);
    // Không dùng matchesGoldenFile: file golden nhị phân không đẩy
    // được qua snapshot-push. Chỉ kiểm tra render không lỗi.
    expect(find.byType(TreasureIslandScreen), findsOneWidget);
  });
}
