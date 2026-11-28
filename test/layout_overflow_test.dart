// test/layout_overflow_test.dart
// Bắt lỗi «RenderFlex overflowed» ở nhiều cỡ màn hình và cỡ chữ.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/widgets/bottle_widget.dart';
import 'package:toan_lop_5/widgets/home_dock.dart';
import 'package:toan_lop_5/widgets/home_hud.dart';
import 'package:toan_lop_5/widgets/letter_dialog.dart';

const _sizes = <String, Size>{
  'nhỏ 320x568': Size(320, 568),
  'chuẩn 360x640': Size(360, 640),
  'lớn 411x891': Size(411, 891),
};
const _textScales = <double>[1.0, 1.3];

Future<void> pumpLayout(
  WidgetTester tester,
  Widget child, {
  required Size size,
  required double textScale,
}) async {
  tester.view.devicePixelRatio = 3.0;
  tester.view.physicalSize = size * 3.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, c) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: TextScaler.linear(textScale)),
        child: c!,
      ),
      home: Scaffold(
        backgroundColor: const Color(0xFF4FC3F7),
        body: child,
      ),
    ),
  );
  await tester.pump();
  expect(tester.takeException(), isNull);
}

/// Chạy một widget ở mọi tổ hợp cỡ màn hình × cỡ chữ.
void layoutCases(String name, Widget Function() build) {
  for (final s in _sizes.entries) {
    for (final k in _textScales) {
      testWidgets('$name · ${s.key} · chữ x$k không tràn', (tester) async {
        await pumpLayout(tester, build(), size: s.value, textScale: k);
      });
    }
  }
}

void main() {
  // HUD với dữ liệu xấu nhất: số rất lớn, chuỗi dài, có chấm đỏ.
  layoutCases(
    'HomeHud',
    () => Align(
      alignment: Alignment.topCenter,
      child: HomeHud(
        stars: 9999,
        coins: 1234567,
        streakDays: 365,
        streakActiveToday: true,
        menuDot: true,
        onMenuTap: () {},
      ),
    ),
  );

  layoutCases(
    'HomeHud (mới bắt đầu)',
    () => Align(
      alignment: Alignment.topCenter,
      child: HomeHud(
        stars: 0,
        coins: 0,
        streakDays: 0,
        streakActiveToday: false,
        menuDot: false,
        onMenuTap: () {},
      ),
    ),
  );

  // Dock đủ 5 ô và có chấm đỏ ở mọi ô.
  layoutCases(
    'HomeDock',
    () => Align(
      alignment: Alignment.bottomCenter,
      child: HomeDock(
        dots: {for (final s in DockSlot.values) s: true},
        onSelect: (_) {},
      ),
    ),
  );

  // Dock 4 ô như đang dùng (chưa có Sân chơi).
  layoutCases(
    'HomeDock 4 ô',
    () => Align(
      alignment: Alignment.bottomCenter,
      child: HomeDock(
        dots: const {DockSlot.quests: true},
        visibleSlots: const [
          DockSlot.map,
          DockSlot.quests,
          DockSlot.shop,
          DockSlot.more,
        ],
        onSelect: (_) {},
      ),
    ),
  );

  // Chai thư (F3) có thư chưa mở.
  layoutCases(
    'BottleWidget',
    () => Align(
      alignment: Alignment.bottomRight,
      child: BottleWidget(hasUnopened: true, onTap: () {}),
    ),
  );

  // Tờ thư (F3) với thư dài nhất 200 ký tự + xu.
  layoutCases(
    'LetterDialog',
    () => LetterDialog(
      text: 'Ba tự hào về con lắm! ' * 9,
      dateLabel: '29/11/2026',
      coins: 50,
      onClose: () {},
    ),
  );
}
