// Test popup Tip: MỘT đồng hồ tổng chạy liên tục khi chuyển
// trang (lỗi cũ: đồng hồ riêng từng trang, lướt qua trang là nút
// đóng kẹt «Đóng (0 giây)» vĩnh viễn) + cấu hình phụ huynh.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/providers/app_providers.dart';
import 'package:toan_lop_5/screens/parent_screen.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/tip_logic.dart';
import 'package:toan_lop_5/widgets/fraction_view.dart';
import 'package:toan_lop_5/widgets/tip_dialog.dart';

import 'parent_fake_data.dart';

const _tips = [
  DailyTip(
    id: 't1',
    grade: 5,
    skill: 'doi_don_vi',
    title: 'Mẹo một',
    body: 'Nội dung mẹo một.',
  ),
  DailyTip(
    id: 't2',
    grade: 5,
    skill: 'doi_don_vi',
    title: 'Mẹo hai',
    body: 'Nội dung mẹo hai.',
  ),
  DailyTip(
    id: 't3',
    grade: 5,
    skill: 'doi_don_vi',
    title: 'Mẹo ba',
    body: 'Nội dung mẹo ba.',
  ),
];

Future<void> _pumpDialog(WidgetTester tester, int configuredSeconds) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              onPressed: () => showDialog<void>(
                context: context,
                barrierDismissible: false,
                builder: (_) => DailyTipDialog(
                  tips: _tips,
                  configuredReadSeconds: configuredSeconds,
                ),
              ),
              child: const Text('Mở mẹo'),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Mở mẹo'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 300));
}

FilledButton _closeButton(WidgetTester tester) =>
    tester.widget<FilledButton>(find.byKey(const ValueKey('tip-close-button')));

void main() {
  group('DailyTipDialog đồng hồ tổng', () {
    testWidgets(
        'chuyển trang qua lại đồng hồ vẫn chạy, hết giờ đóng được, '
        'không kẹt «Đóng (0 giây)»', (tester) async {
      await _pumpDialog(tester, 3);
      expect(find.text('Mẹo một'), findsOneWidget);
      expect(find.text('Đóng (3 giây)'), findsOneWidget);
      expect(_closeButton(tester).onPressed, isNull);

      // Sang trang 2: đồng hồ không chạy lại từ đầu.
      await tester.tap(find.text('Sau'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Mẹo hai'), findsOneWidget);
      expect(find.text('Đóng (3 giây)'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Đóng (2 giây)'), findsOneWidget);

      // Sang trang 3 rồi quay lại trang 2: đồng hồ vẫn chạy tiếp.
      await tester.tap(find.text('Sau'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Mẹo ba'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Đóng (1 giây)'), findsOneWidget);

      await tester.tap(find.text('Trước'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('Mẹo hai'), findsOneWidget);
      expect(find.text('Đóng (1 giây)'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 700));
      expect(find.text('Đóng (0 giây)'), findsNothing);
      expect(find.text('Đóng'), findsOneWidget);
      expect(_closeButton(tester).onPressed, isNotNull);

      await tester.tap(find.byKey(const ValueKey('tip-close-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(DailyTipDialog), findsNothing);
      expect(tester.takeException(), isNull);
    });

    testWidgets('cấu hình 0 giây đóng ngay được', (tester) async {
      await _pumpDialog(tester, 0);
      expect(find.text('Đóng'), findsOneWidget);
      expect(_closeButton(tester).onPressed, isNotNull);
      await tester.tap(find.byKey(const ValueKey('tip-close-button')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(DailyTipDialog), findsNothing);
    });

    testWidgets('cấu hình cố định đúng số giây cho cả popup', (tester) async {
      await _pumpDialog(tester, 5);
      expect(find.text('Đóng (5 giây)'), findsOneWidget);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('Đóng (3 giây)'), findsOneWidget);
      expect(_closeButton(tester).onPressed, isNull);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Đóng'), findsOneWidget);
      expect(_closeButton(tester).onPressed, isNotNull);
    });
  });

  group('Góc phụ huynh cấu hình thời gian đọc mẹo', () {
    setUpAll(() {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
      AppDatabase.testDatabasePath = inMemoryDatabasePath;
    });

    testWidgets('chọn 10 giây thì lưu provider + DB', (tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(360, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final fakeDb = ParentFakeDb();
      final container = ProviderContainer(
        overrides: parentTestOverrides(fakeDb),
      );
      addTearDown(container.dispose);

      // Font thật để đo chữ như máy thật (font test mặc định rộng
      // bất thường làm hàng tab tràn giả).
      await tester.runAsync(loadTestFonts);
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: MaterialApp(
            theme: ThemeData(fontFamily: 'Nunito'),
            home: const ParentScreen(),
          ),
        ),
      );
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.enterText(find.byType(TextField).first, '1234');
      await tester.tap(find.text('Mở khóa'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pump();

      await tester.tap(find.text('Hồ sơ & Cài đặt'));
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.scrollUntilVisible(
        find.text('Thời gian đọc mẹo hay'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      expect(find.text('Thời gian đọc mẹo hay'), findsOneWidget);
      expect(find.text('Tự động'), findsOneWidget);
      expect(find.text('Không chờ'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('10 giây'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pump();
      final chip = find.ancestor(
        of: find.text('10 giây'),
        matching: find.byType(ChoiceChip),
      );
      expect(tester.getSize(chip).height, greaterThanOrEqualTo(48));
      await tester.tap(find.text('10 giây'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(container.read(tipReadSecondsProvider), 10);
      expect(fakeDb.tipReadSecondsValue, 10);
      expect(tester.takeException(), isNull);
    });

    testWidgets('tip chứa phân số render qua RichMathText, không hiện 1/2',
        (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: DailyTipDialog(
              tips: [
                DailyTip(
                  id: 'tf',
                  grade: 5,
                  skill: 'phan_so',
                  title: 'Nhớ 1/2 nhé',
                  body: 'Một nửa viết là 1/2, ba phần tư là 3/4.',
                ),
              ],
              configuredReadSeconds: 0,
            ),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(RichMathText), findsNWidgets(2));
      expect(find.textContaining('1/2'), findsNothing);
      expect(find.textContaining('3/4'), findsNothing);
    });
  });
}
