import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/focus_lock_guard.dart';
import 'package:toan_lop_5/services/focus_lock_service.dart';

void main() {
  const channel = MethodChannel('vn.tinker.toan_lop_5/focus_lock');
  final calls = <String>[];
  var guardEnabled = true;

  setUp(() {
    calls.clear();
    guardEnabled = true;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      calls.add(call.method);
      if (call.method == 'enter') {
        return guardEnabled;
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });

  Widget app({required bool locked}) {
    return MaterialApp(
      home: Builder(
        builder: (context) => Scaffold(
          body: Center(
            child: ElevatedButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => FocusLockGuard(
                    locked: locked,
                    verifyPin: (pin) async => pin == '1234',
                    child: Scaffold(
                      appBar: AppBar(title: const Text('Làm bài')),
                      body: const Center(child: Text('Câu hỏi')),
                    ),
                  ),
                ),
              ),
              child: const Text('Vào bài'),
            ),
          ),
        ),
      ),
    );
  }

  testWidgets(
      'đang khóa: vào bài gọi enter, Back hiện ô PIN, PIN đúng mới thoát',
      (tester) async {
    await tester.pumpWidget(app(locked: true));
    await tester.tap(find.text('Vào bài'));
    await tester.pumpAndSettle();
    expect(find.text('Câu hỏi'), findsOneWidget);
    expect(calls, contains('enter'));

    // Bấm nút quay lại trên AppBar: không thoát, hiện ô PIN.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Đang làm bài mà! 🦊'), findsOneWidget);
    expect(find.text('Câu hỏi'), findsOneWidget);

    // PIN sai: vẫn ở lại.
    await tester.enterText(find.byType(TextField), '9999');
    await tester.tap(find.text('Thoát bài'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('PIN chưa đúng, thử lại nhé.'), findsOneWidget);
    expect(find.text('Câu hỏi'), findsOneWidget);

    // PIN đúng: thoát về màn trước và gỡ khóa.
    await tester.enterText(find.byType(TextField), '1234');
    await tester.tap(find.text('Thoát bài'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(find.text('Vào bài'), findsOneWidget);
    expect(calls, contains('exit'));
  });

  testWidgets('gác cổng chưa bật: vào bài hiện nhắc bật khóa cứng',
      (tester) async {
    guardEnabled = false;
    await tester.pumpWidget(app(locked: true));
    await tester.tap(find.text('Vào bài'));
    await tester.pumpAndSettle();
    expect(find.text('Khóa cứng chưa bật 🦊'), findsOneWidget);
    await tester.tap(find.text('Làm bài tiếp'));
    await tester.pumpAndSettle();
    expect(find.text('Câu hỏi'), findsOneWidget);
  });

  testWidgets('không khóa: không gọi enter, Back thoát bình thường',
      (tester) async {
    await tester.pumpWidget(app(locked: false));
    await tester.tap(find.text('Vào bài'));
    await tester.pumpAndSettle();
    expect(calls, isNot(contains('enter')));

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Vào bài'), findsOneWidget);
  });

  test('lockStatus đọc trạng thái quyền + chẩn đoán từ kênh native',
      () async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'lockStatus') {
        return <String, dynamic>{
          'overlayPermission': true,
          'usageAccess': false,
          'active': false,
          'serviceRunning': false,
          'lastForegroundPkg': 'com.sec.android.app.launcher',
          'overlayShown': false,
          'overlayCount': 2,
          'pullBackCount': 3,
        };
      }
      return null;
    });
    final status = await FocusLockService.lockStatus();
    expect(status, isNotNull);
    expect(status!.overlayPermission, isTrue);
    expect(status.usageAccess, isFalse);
    expect(status.ready, isFalse);
    expect(status.lastForegroundPkg, 'com.sec.android.app.launcher');
    expect(status.overlayCount, 2);
    expect(status.pullBackCount, 3);
  });
}
