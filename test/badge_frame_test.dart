// Test widget BadgeFrame: huy hiệu chưa xem (isNew) hiện chấm đỏ,
// đã xem thì không.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'test_asset_cache.dart';
import 'package:toan_lop_5/widgets/badge_frame.dart';

void main() {
  setUpAll(useDiskAssets);
  testWidgets('isNew = true hiện chấm đỏ «Mới»', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: BadgeFrame(icon: 'star', tier: 0, earned: true, isNew: true),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('badge-new-dot')), findsOneWidget);
  });

  testWidgets('isNew = false không hiện chấm đỏ', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: BadgeFrame(icon: 'star', tier: 0, earned: true),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('badge-new-dot')), findsNothing);
  });

  testWidgets('chưa đạt + isNew vẫn hiện chấm đỏ (không tràn)', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: BadgeFrame(
                icon: 'star', tier: 0, earned: false, isNew: true, size: 76),
          ),
        ),
      ),
    );
    expect(find.byKey(const ValueKey('badge-new-dot')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
