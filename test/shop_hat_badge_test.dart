// Mũ tuần lộc hiện trên sân khấu + huy hiệu Noel không che cáo
// (anh chụp ảnh báo 08/12/2026: chọn mũ mà cáo không đội, huy
// hiệu đỏ đè đầu/vương miện cáo).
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
    final hat = items.firstWhere((i) => i.id == 'hat_reindeer');

    test('mũ tuần lộc đọc đúng fit từ config thật', () {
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
          equippedLoadout({'hat_reindeer', 'boat_gold'}, outfits, items);
      expect(loadout.accessories.map((a) => a.id), ['hat_reindeer']);
      expect(loadout.boat?.id, 'boat_gold');
    });

    test('withAccessory thay món cùng slot, restore về món đã trang bị',
        () {
      final captainHat = items.firstWhere((i) => i.id == 'hat_captain');
      var loadout = const Loadout(outfit: noneOutfit).withAccessory(captainHat);
      loadout = loadout.withAccessory(hat);
      expect(loadout.accessories.map((a) => a.id), ['hat_reindeer']);
      loadout = loadout.restoreAccessorySlot('hat', captainHat);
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
    await tester.pumpWidget(
      ProviderScope(
        overrides: shopTestOverrides(),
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

  Finder hatOnStage() => find.descendant(
        of: find.byType(OutfitMascot),
        matching: find.byWidgetPredicate(
            (w) => w is GameImage && w.assetPath.contains('hat_reindeer')),
      );

  testWidgets('chọn mũ tuần lộc ở tab Noel thì cáo đội mũ trên sân khấu',
      (tester) async {
    await pumpShop(tester);
    await tester.tap(find.text('Noel').first);
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(hatOnStage(), findsNothing);
    await tester.tap(find.text('Mũ tuần lộc'));
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tester.takeException(), isNull);
    expect(hatOnStage(), findsOneWidget);
    // Bỏ chọn: mũ rời đầu cáo (chưa mua/trang bị).
    await tester.tap(find.text('Mũ tuần lộc'));
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(hatOnStage(), findsNothing);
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
              .overrideWith((ref) async => {'hat_reindeer'}),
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
    expect(hatOnStage(), findsOneWidget);
  });
}
