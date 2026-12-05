import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/game_image.dart';
import 'test_asset_cache.dart';
import 'package:toan_lop_5/game/map/boat_scene.dart';
import 'package:toan_lop_5/game/mascot/emote_logic.dart';
import 'package:toan_lop_5/game/mascot/mascot_controller.dart';
import 'package:toan_lop_5/game/mascot/outfit_mascot.dart';
import 'package:toan_lop_5/game/mascot/outfits.dart';
import 'package:toan_lop_5/game/shop/loadout.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';
import 'package:toan_lop_5/game/shop/shop_stage.dart';

void main() {
  setUpAll(useDiskAssets);
  testWidgets('ShopStage render kiểm chứng', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(760, 320);
    addTearDown(tester.view.resetPhysicalSize);
    ShopItem item(String id, String slot, double cx, double hullY, double feet) =>
        ShopItem(
          id: id,
          name: id,
          slot: slot,
          price: 0,
          asset: 'assets/images/items/$id.webp',
          anchorX: 0.5,
          anchorY: 0.5,
          anchorScale: 1,
          rideCx: cx,
          rideHullY: hullY,
          rideFeet: feet,
        );
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: Builder(builder: (context) {
              return FutureBuilder(
                future: Future.wait([
                  precacheImage(
                      gameImageProvider('assets/images/items/boat_gold.webp'),
                      context),
                  precacheImage(
                      gameImageProvider('assets/images/items/flag_special.webp'),
                      context),
                  precacheImage(
                      gameImageProvider('assets/images/outfits/outfit_captain_happy.webp'),
                      context),
                ]),
                builder: (context, snap) => SizedBox(
                  height: 280,
                  child: ShopStage(
                    preview: Loadout(
                      outfit: const Outfit(
                        id: 'captain',
                        name: 'Thuyền trưởng',
                        parts: [],
                        price: 220,
                        rarity: 'rare',
                        emote: Emote.cheer,
                      ),
                      boat: item('boat_gold', 'boat', 0.46, 0.725, 0.82),
                      flag: item('flag_special', 'flag', 0.5, 0.7, 0.8),
                    ),
                    controller: MascotController(),
                    defaultBoat: item('boat_wood', 'boat', 0.44, 0.705, 0.8),
                    animate: false,
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 2));
    });
    await tester.pump(const Duration(milliseconds: 300));
    // Không dùng matchesGoldenFile: file golden nhị phân không đẩy
    // được qua snapshot-push. Kiểm tra đủ ba phần trong cảnh (F9).
    expect(tester.takeException(), isNull);
    expect(find.byType(OutfitMascot), findsOneWidget);
    expect(find.byType(IslandFlag), findsOneWidget);
    expect(find.byType(BoatScene), findsOneWidget);
  });
}
