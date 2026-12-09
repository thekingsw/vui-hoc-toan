// Phụ kiện hiện trên sân khấu + huy hiệu Noel không che cáo
// (anh chụp ảnh báo 08/12/2026: chọn mũ mà cáo không đội, huy
// hiệu đỏ đè đầu/vương miện cáo). Mũ tuần lộc sau đó đã chuyển
// thành bộ Cáo tuần lộc (xem reindeer_outfit_test.dart); test
// phụ kiện dùng mũ thuyền trưởng.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/game_image.dart';
import 'package:toan_lop_5/game/mascot/mascot_anchors.dart';
import 'package:toan_lop_5/game/mascot/outfit_mascot.dart';
import 'package:toan_lop_5/game/mascot/outfits.dart';
import 'package:toan_lop_5/game/shop/loadout.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';
import 'package:toan_lop_5/game/shop/shop_screen.dart';
import 'package:toan_lop_5/providers/app_providers.dart';

import 'parent_fake_data.dart' show loadTestFonts;
import 'shop_fake_data.dart';
import 'test_asset_cache.dart';

Map<String, dynamic> _config(String name) =>
    jsonDecode(File('assets/config/$name').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  setUpAll(useDiskAssets);

  group('phụ kiện gắn lên linh vật', () {
    final items = parseShopItems(_config('shop_items.json'));
    final hat = items.firstWhere((i) => i.id == 'hat_captain');

    test('mũ thuyền trưởng đọc đúng fit từ config thật', () {
      expect(hat.slot, 'hat');
      expect(hat.isMascotItem, isTrue);
      expect(hat.fitMount, 'hat');
      expect(hat.fitScale, 0.46);
      expect(hat.fitPivotX, 0.5);
      expect(hat.fitPivotY, 0.86);
    });

    test('accessoryRect: pivot của mũ khớp điểm neo đầu cáo', () {
      final anchors = parseMascotAnchors(_config('mascot_anchors.json'));
      const canvas = 200.0;
      final rect = accessoryRect(
          canvas: canvas, item: hat, anchors: anchors, mood: MascotMood.happy)!;
      expect(rect.width, closeTo(0.46 * canvas, 0.001));
      // Điểm pivot trên khung mũ trùng điểm neo hat (0.43, 0.25).
      expect(rect.left + hat.fitPivotX * rect.width,
          closeTo(0.43 * canvas, 0.001));
      expect(rect.top + hat.fitPivotY * rect.height,
          closeTo(0.25 * canvas, 0.001));
    });

    test('equippedLoadout gồm mũ đang trang bị', () {
      final outfits = parseOutfits(_config('outfits.json'));
      final loadout =
          equippedLoadout({'hat_captain', 'boat_gold'}, outfits, items);
      expect(loadout.accessories.map((a) => a.id), ['hat_captain']);
      expect(loadout.boat?.id, 'boat_gold');
    });

    test('withAccessory thay món cùng slot, restore về món đã trang bị',
        () {
      final strawHat = items.firstWhere((i) => i.id == 'hat_straw');
      var loadout = const Loadout(outfit: noneOutfit).withAccessory(hat);
      loadout = loadout.withAccessory(strawHat);
      expect(loadout.accessories.map((a) => a.id), ['hat_straw']);
      loadout = loadout.restoreAccessorySlot('hat', hat);
      expect(loadout.accessories.map((a) => a.id), ['hat_captain']);
      loadout = loadout.restoreAccessorySlot('hat', null);
      expect(loadout.accessories, isEmpty);
    });
  });

  Future<void> pumpShop(WidgetTester tester) async {
    tester.view.devicePixelRatio = 2.0;
    tester.view.physicalSize = const Size(360, 800) * 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.runAsync(loadTestFonts);
    // Nạp trước catalog/trang bị như app thật (màn chính đã watch
    // các provider này trước khi vào cửa hàng) — không thì sân
    // khấu chốt bộ xem trước rỗng ở khung hình đầu.
    final container = ProviderContainer(overrides: shopTestOverrides());
    addTearDown(container.dispose);
    await tester.runAsync(() async {
      await container.read(equippedItemsProvider.future);
      await container.read(ownedItemsProvider.future);
      await container.read(outfitsProvider.future);
      await container.read(shopItemsProvider.future);
    });
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: ThemeData(
            colorScheme: ColorScheme.fromSeed(
              seedColor: const Color(0xFF00897B),
              secondary: const Color(0xFFF57C00),
            ),
            useMaterial3: true,
            fontFamily: 'Nunito',
          ),
          home: const ShopScreen(),
        ),
      ),
    );
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Finder accessoryOnStage(String itemId) => find.descendant(
        of: find.byType(OutfitMascot),
        matching: find.byWidgetPredicate(
            (w) => w is GameImage && w.assetPath.contains(itemId)),
      );

  Finder outfitArtOnStage(String outfitId) => find.descendant(
        of: find.byType(OutfitMascot),
        matching: find.byWidgetPredicate((w) =>
            w is Image &&
            ((w.image is FileImage &&
                    (w.image as FileImage)
                        .file
                        .path
                        .contains('outfit_$outfitId')) ||
                (w.image is AssetImage &&
                    (w.image as AssetImage)
                        .assetName
                        .contains('outfit_$outfitId')))),
      );

  testWidgets(
      'chọn Cáo tuần lộc ở tab Noel: cáo mặc bộ, mũ/khăn bị cởi; '
      'bỏ chọn phụ kiện hiện lại', (tester) async {
    await pumpShop(tester);
    // Bé đang mặc Du lịch biển + đội mũ thuyền trưởng + khăn đỏ.
    expect(accessoryOnStage('hat_captain'), findsOneWidget);
    expect(accessoryOnStage('scarf_red'), findsOneWidget);
    await tester.tap(find.text('Noel').first);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.text('Mũ tuần lộc'), findsNothing);
    await tester.tap(find.text('Cáo tuần lộc'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(outfitArtOnStage('reindeer'), findsOneWidget);
    expect(accessoryOnStage('hat_captain'), findsNothing);
    expect(accessoryOnStage('scarf_red'), findsNothing);
    // Bỏ chọn: về bộ đang mặc, mũ/khăn hiện lại như cũ.
    await tester.tap(find.text('Cáo tuần lộc'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(accessoryOnStage('hat_captain'), findsOneWidget);
    expect(accessoryOnStage('scarf_red'), findsOneWidget);
  });

  testWidgets('huy hiệu Noel không giao vùng cáo ở 360x800', (tester) async {
    await pumpShop(tester);
    final badgeRect = tester.getRect(find.byType(NoelEventBadge));
    final mascotRect = tester.getRect(find.byType(OutfitMascot));
    expect(badgeRect.overlaps(mascotRect), isFalse,
        reason: 'badge $badgeRect mascot $mascotRect');
    // Huy hiệu ở nửa phải sân khấu (vùng trời trống), chạm ≥48dp.
    expect(badgeRect.left, greaterThan(180));
    expect(badgeRect.height, greaterThanOrEqualTo(48));
  });

  testWidgets('mũ đã trang bị hiện ở mọi nơi vẽ cáo (không cần xem trước)',
      (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          equippedItemsProvider
              .overrideWith((ref) async => {'hat_captain'}),
          shopItemsProvider.overrideWith((ref) async => shopTestItems),
          outfitsProvider.overrideWith((ref) async => shopTestOutfits),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: OutfitMascot(mood: MascotMood.happy, size: 160),
          ),
        ),
      ),
    );
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(accessoryOnStage('hat_captain'), findsOneWidget);
  });
}
