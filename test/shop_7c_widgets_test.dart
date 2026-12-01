// Test widget F7 mục 7C: hộp tính tiền Chợ đảo, bảng Ống heo,
// thanh Ước mơ, thẻ công trình Đảo của tớ.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/island/island_build_logic.dart';
import 'package:toan_lop_5/game/shop/market_logic.dart';
import 'package:toan_lop_5/game/shop/shop_7c_widgets.dart';
import 'package:toan_lop_5/screens/my_island_screen.dart';

Future<void> _pump(WidgetTester tester, Widget child) async {
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
  await tester.pump();
}

void main() {
  const deal = MarketDeal(
    entry: MarketEntry(id: 'outfit_diver', name: 'Thợ lặn', price: 150),
    percent: 20,
    salePrice: 120,
  );

  testWidgets('MarketBuyDialog: nhập sai hiện gợi ý, đúng mới mua giá giảm',
      (tester) async {
    var boughtDiscounted = 0;
    var boughtOriginal = 0;
    await _pump(
      tester,
      MarketBuyDialog(
        deal: deal,
        onBuyDiscounted: () => boughtDiscounted++,
        onBuyOriginal: () => boughtOriginal++,
      ),
    );
    expect(find.textContaining('Giá gốc 150 xu'), findsOneWidget);

    // Nhập sai → gợi ý bước 1, chưa mua được giá giảm.
    await tester.enterText(find.byType(TextField), '100');
    await tester.tap(find.text('Kiểm tra'));
    await tester.pump();
    expect(find.textContaining('20% của 150 là 30'), findsOneWidget);
    expect(boughtDiscounted, 0);

    // Nhập sai lần 2 → gợi ý bước 2.
    await tester.enterText(find.byType(TextField), '110');
    await tester.tap(find.text('Kiểm tra'));
    await tester.pump();
    expect(find.textContaining('150 − 30 = ?'), findsOneWidget);

    // Nhập đúng → nút mua giá giảm.
    await tester.enterText(find.byType(TextField), '120');
    await tester.tap(find.text('Kiểm tra'));
    await tester.pump();
    expect(find.text('Mua — 120 xu'), findsOneWidget);
    await tester.tap(find.text('Mua — 120 xu'));
    expect(boughtDiscounted, 1);
    expect(boughtOriginal, 0);
  });

  testWidgets('MarketBuyDialog: mua giá gốc không cần tính', (tester) async {
    var boughtOriginal = 0;
    await _pump(
      tester,
      MarketBuyDialog(
        deal: deal,
        onBuyDiscounted: () {},
        onBuyOriginal: () => boughtOriginal++,
      ),
    );
    await tester.tap(find.text('Mua giá gốc — 150 xu'));
    expect(boughtOriginal, 1);
  });

  testWidgets('PiggySheet: hiện phép tính lãi + nút cất/rút gọi callback',
      (tester) async {
    final deposits = <int>[];
    final withdrawals = <int>[];
    var claimed = 0;
    await _pump(
      tester,
      PiggySheet(
        balance: 200,
        coins: 80,
        interestDue: true,
        onDeposit: deposits.add,
        onWithdraw: withdrawals.add,
        onClaimInterest: () => claimed++,
      ),
    );
    expect(find.textContaining('Có 200 xu × 10% = 20 xu lãi'),
        findsOneWidget);
    await tester.tap(find.text('Nhận lãi Chủ nhật: +20 xu'));
    expect(claimed, 1);
    await tester.tap(find.text('50 xu').first);
    expect(deposits, [50]);
    await tester.tap(find.text('Tất cả (200 xu)'));
    expect(withdrawals, [200]);
    // Nút cất 100 xu bị vô hiệu vì ví chỉ còn 80.
    final btn100 = tester.widget<FilledButton>(
      find.ancestor(
          of: find.text('100 xu').first, matching: find.byType(FilledButton)),
    );
    expect(btn100.onPressed, isNull);
  });

  testWidgets('WishBar: còn thiếu / đủ xu', (tester) async {
    await _pump(
      tester,
      const WishBar(itemName: 'Kính lặn', price: 450, coins: 365),
    );
    expect(find.textContaining('Còn 85 xu nữa là có Kính lặn!'),
        findsOneWidget);
    await _pump(
      tester,
      const WishBar(itemName: 'Kính lặn', price: 450, coins: 500),
    );
    expect(find.textContaining('Đủ xu mua Kính lặn rồi'), findsOneWidget);
  });

  testWidgets('IslandBuildCard: chưa xây / đang cấp / tối đa / thiếu xu',
      (tester) async {
    const b = IslandBuilding(
        id: 'lighthouse', name: 'Hải đăng', desc: 'Đèn soi đường.',
        prices: [90, 200, 400]);
    var upgrades = 0;
    await _pump(
      tester,
      IslandBuildCard(
          building: b, level: 0, coins: 100, onUpgrade: () => upgrades++),
    );
    expect(find.text('Xây — 90 xu'), findsOneWidget);
    await tester.tap(find.text('Xây — 90 xu'));
    expect(upgrades, 1);

    await _pump(
      tester,
      IslandBuildCard(building: b, level: 1, coins: 100, onUpgrade: () {}),
    );
    expect(find.textContaining('Còn thiếu 100 xu'), findsOneWidget);

    await _pump(
      tester,
      IslandBuildCard(building: b, level: 3, coins: 9999, onUpgrade: () {}),
    );
    expect(find.text('Đã cấp cao nhất!'), findsOneWidget);
  });
}
