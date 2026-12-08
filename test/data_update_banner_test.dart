// Test banner thông báo cập nhật: hiện tới khi người dùng bấm
// đóng, không tự biến mất như SnackBar cũ (~4 giây).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/providers/app_providers.dart';
import 'package:toan_lop_5/widgets/data_update_banner.dart';

void main() {
  testWidgets('banner không tự tắt, bấm X mới mất và xóa provider',
      (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    container.read(dataUpdateNoticeProvider.notifier).state =
        'Có bài học mới vừa được cập nhật!';

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: DataUpdateNoticeBanner(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    expect(find.text('Có bài học mới vừa được cập nhật!'), findsOneWidget);

    // Chờ lâu hơn SnackBar cũ rất nhiều: banner vẫn còn nguyên.
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Có bài học mới vừa được cập nhật!'), findsOneWidget);
    expect(container.read(dataUpdateNoticeProvider), isNotNull);

    final close = find.byKey(const ValueKey('data-update-banner-close'));
    final size = tester.getSize(close);
    expect(size.width, greaterThanOrEqualTo(48));
    expect(size.height, greaterThanOrEqualTo(48));

    await tester.tap(close);
    await tester.pump();
    expect(find.text('Có bài học mới vừa được cập nhật!'), findsNothing);
    expect(container.read(dataUpdateNoticeProvider), isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('không có thông báo thì banner ẩn hẳn', (tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: Scaffold(body: DataUpdateNoticeBanner()),
        ),
      ),
    );
    await tester.pump();
    expect(find.byIcon(Icons.cloud_done_outlined), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
