import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/game_image.dart';
import 'test_asset_cache.dart';
import 'package:toan_lop_5/game/map/boat_scene.dart';
import 'package:toan_lop_5/game/mascot/outfits.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';

void main() {
  setUpAll(useDiskAssets);
  testWidgets('BoatScene golden — 3 thuyền', (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(900, 320);
    addTearDown(tester.view.resetPhysicalSize);
    ShopItem boat(String id, double cx, double hullY, double feet) => ShopItem(
          id: id,
          name: id,
          slot: 'boat',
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
            backgroundColor: const Color(0xFFB3E5FC),
            body: Builder(builder: (context) {
              return FutureBuilder(
                future: Future.wait([
                  precacheImage(
                      gameImageProvider('assets/images/items/boat_wood.webp'),
                      context),
                  precacheImage(
                      gameImageProvider('assets/images/items/boat_star.webp'),
                      context),
                  precacheImage(
                      gameImageProvider('assets/images/items/boat_gold.webp'),
                      context),
                  precacheImage(
                      gameImageProvider('assets/images/outfits/outfit_none_neutral.webp'),
                      context),
                ]),
                builder: (context, snap) => Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    BoatScene(
                        outfit: noneOutfit,
                        boat: boat('boat_wood', 0.44, 0.705, 0.8),
                        size: 280,
                        animate: false),
                    BoatScene(
                        outfit: noneOutfit,
                        boat: boat('boat_star', 0.5, 0.695, 0.8),
                        size: 280,
                        animate: false),
                    BoatScene(
                        outfit: noneOutfit,
                        boat: boat('boat_gold', 0.46, 0.725, 0.82),
                        size: 280,
                        animate: false),
                  ],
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
    // được qua snapshot-push. Chỉ kiểm tra render không lỗi.
    expect(tester.takeException(), isNull);
    expect(find.byType(BoatScene), findsNWidgets(3));
  });
}
