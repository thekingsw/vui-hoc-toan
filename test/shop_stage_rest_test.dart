import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/game_image.dart';
import 'test_asset_cache.dart';
import 'package:toan_lop_5/game/map/boat_scene.dart';
import 'package:toan_lop_5/game/mascot/emote_logic.dart';
import 'package:toan_lop_5/game/mascot/mascot_controller.dart';
import 'package:toan_lop_5/game/mascot/outfits.dart';
import 'package:toan_lop_5/game/shop/loadout.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';
import 'package:toan_lop_5/game/shop/shop_stage.dart';

ShopItem _item(String id, String slot) => ShopItem(
      id: id,
      name: id,
      slot: slot,
      price: 0,
      asset: 'assets/images/items/$id.webp',
      anchorX: 0.5,
      anchorY: 0.5,
      anchorScale: 1,
      rideCx: 0.44,
      rideHullY: 0.705,
      rideFeet: 0.8,
    );

Outfit _outfit(String id) => Outfit(
      id: id,
      name: id,
      parts: const [],
      price: 0,
      rarity: 'common',
      emote: Emote.cheer,
    );

void main() {
  setUpAll(useDiskAssets);
  testWidgets(
      'thuyền nghỉ ở bên trái (tâm 30% chiều rộng) sau nhiều lần chọn item liên tiếp',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(411, 915);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = MascotController();

    Widget stage(Loadout preview) => ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: Builder(builder: (context) {
                return FutureBuilder(
                  future: Future.wait([
                    precacheImage(
                        gameImageProvider('assets/images/items/boat_gold.webp'),
                        context),
                    precacheImage(
                        gameImageProvider('assets/images/items/boat_wood.webp'),
                        context),
                    precacheImage(
                        gameImageProvider('assets/images/outfits/outfit_captain_happy.webp'),
                        context),
                    precacheImage(
                        gameImageProvider('assets/images/outfits/outfit_cool_happy.webp'),
                        context),
                  ]),
                  builder: (context, snap) => SizedBox(
                    height: 329,
                    child: ShopStage(
                      preview: preview,
                      controller: controller,
                      defaultBoat: _item('boat_wood', 'boat'),
                    ),
                  ),
                );
              }),
            ),
          ),
        );

    double boatCx() => tester.getCenter(find.byType(BoatScene)).dx;
    double boatOpacity() {
      final op = find.ancestor(
          of: find.byType(BoatScene), matching: find.byType(Opacity));
      return tester.widget<Opacity>(op.first).opacity;
    }

    const restCx = 411 * boatRestCx;

    // Mở cửa hàng: thuyền trượt vào rồi dừng ở bên trái.
    await tester.pumpWidget(stage(Loadout(
        outfit: _outfit('captain'), boat: _item('boat_gold', 'boat'))));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    // Bơm nhiều khung nhỏ để post-frame + hoạt cảnh vào chạy hết.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(tester.takeException(), isNull);
    expect(boatCx(), closeTo(restCx, 2));

    // Chọn item liên tiếp nhiều lần: mỗi lần thuyền chạy lại
    // phải→trái và luôn kết thúc ở vị trí nghỉ bên trái.
    final changes = <Loadout>[
      Loadout(outfit: _outfit('cool'), boat: _item('boat_gold', 'boat')),
      Loadout(outfit: _outfit('cool'), boat: _item('boat_wood', 'boat')),
      Loadout(outfit: _outfit('captain'), boat: _item('boat_wood', 'boat')),
      Loadout(outfit: _outfit('captain'), boat: _item('boat_gold', 'boat')),
    ];
    for (final next in changes) {
      await tester.pumpWidget(stage(next));
      // Trong lúc chạy: khi thuyền đang hiện rõ (opacity > 0,5)
      // thì tâm thuyền không bao giờ đi sang phải.
      var prevCx = boatCx();
      var prevOpacity = boatOpacity();
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        final cx = boatCx();
        final op = boatOpacity();
        if (op > 0.5 && prevOpacity > 0.5) {
          expect(cx, lessThanOrEqualTo(prevCx + 1e-6),
              reason: 'thuyền đi sang phải khi đang hiện rõ');
        }
        prevCx = cx;
        prevOpacity = op;
      }
      expect(boatCx(), closeTo(restCx, 2));
    }
  });
}
