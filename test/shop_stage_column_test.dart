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
  testWidgets('ShopStage trong đúng cấu trúc shop_screen (Column)',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(411, 915);
    addTearDown(tester.view.resetPhysicalSize);
    final controller = MascotController();
    final stageH = (915 * 0.36).clamp(220.0, double.infinity);

    Widget screen(Loadout preview) => ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: SafeArea(
                child: Column(
                  children: [
                    const Padding(
                      padding: EdgeInsets.fromLTRB(8, 8, 16, 4),
                      child: Row(children: [
                        Icon(Icons.arrow_back),
                        Text('Sạp của Cáo'),
                        Spacer(),
                        Text('50'),
                      ]),
                    ),
                    SizedBox(
                      height: stageH,
                      child: Builder(builder: (context) {
                        return FutureBuilder(
                          future: Future.wait([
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
                          builder: (context, snap) => ShopStage(
                            preview: preview,
                            controller: controller,
                            defaultBoat: _item('boat_wood', 'boat'),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 48),
                    const Expanded(child: SizedBox()),
                    const SizedBox(height: 56),
                  ],
                ),
              ),
            ),
          ),
        );

    await tester.pumpWidget(screen(Loadout(
        outfit: _outfit('captain'), boat: _item('boat_wood', 'boat'))));
    await tester.runAsync(() async {
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    final stageSize = tester.getSize(find.byType(ShopStage));
    final boatCx = tester.getCenter(find.byType(BoatScene)).dx;
    // ignore: avoid_print
    print('STAGE_SIZE=$stageSize BOAT_CX=$boatCx');
    expect(tester.takeException(), isNull);
    expect(boatCx, closeTo(411 * boatRestCx, 2));
  });
}
