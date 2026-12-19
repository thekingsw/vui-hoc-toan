// Bộ Cáo tuần lộc thay Mũ tuần lộc (anh chốt 08/12/2026: mũ
// riêng xấu, không ăn nhập — làm thành bộ nguyên con, mặc vào
// là cởi các đồ khác ra, không làm đồ phụ kiện riêng nữa).
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/game/game_image.dart';
import 'package:toan_lop_5/game/mascot/outfit_mascot.dart';
import 'package:toan_lop_5/game/mascot/outfits.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';
import 'package:toan_lop_5/providers/app_providers.dart';
import 'package:toan_lop_5/services/database_service.dart';

import 'shop_fake_data.dart';
import 'test_asset_cache.dart';

Map<String, dynamic> _config(String name) =>
    jsonDecode(File('assets/config/$name').readAsStringSync())
        as Map<String, dynamic>;

void main() {
  setUpAll(useDiskAssets);

  final outfits = parseOutfits(_config('outfits.json'));
  final items = parseShopItems(_config('shop_items.json'));
  Outfit outfit(String id) => outfits.singleWhere((o) => o.id == id);
  ShopItem item(String id) => items.singleWhere((i) => i.id == id);

  group('catalog bộ Cáo tuần lộc', () {
    test('bộ reindeer đúng giá/event/giới tính, không còn mũ riêng', () {
      final reindeer = outfit('reindeer');
      expect(reindeer.name, 'Cáo tuần lộc');
      expect(reindeer.price, 180);
      expect(reindeer.rarity, 'common');
      expect(reindeer.gender, 'all');
      expect(reindeer.event, 'noel');
      expect(reindeer.parts, isEmpty);
      expect(reindeer.ownedId, 'outfit_reindeer');
      // Bé trai lẫn bé gái đều thấy bộ này.
      expect(outfitsForGender(outfits, 'boy').map((o) => o.id),
          contains('reindeer'));
      expect(outfitsForGender(outfits, 'girl').map((o) => o.id),
          contains('reindeer'));
      // Không bán mũ tuần lộc riêng nữa; phụ kiện cũ khác giữ nguyên.
      expect(items.where((i) => i.id == 'hat_reindeer'), isEmpty);
      expect(items.map((i) => i.id),
          containsAll(['hat_captain', 'goggles_dive', 'scarf_red']));
    });

    test('isFullBody: bộ nguyên con true, bộ thường/không mặc false', () {
      for (final id in ['reindeer', 'snow_princess', 'christmas', 'princess']) {
        expect(outfit(id).isFullBody, isTrue, reason: id);
      }
      for (final id in ['voyage', 'diver', 'captain', 'pirate']) {
        expect(outfit(id).isFullBody, isFalse, reason: id);
      }
      expect(noneOutfit.isFullBody, isFalse);
    });
  });

  group('mặc bộ nguyên con thì cởi phụ kiện', () {
    Finder accessoryOnMascot(String itemId) => find.descendant(
          of: find.byType(OutfitMascot),
          matching: find.byWidgetPredicate(
              (w) => w is GameImage && w.assetPath.contains(itemId)),
        );

    Future<void> pumpMascot(
      WidgetTester tester, {
      required Set<String> equipped,
      Outfit? previewOutfit,
      List<ShopItem>? previewAccessories,
    }) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            equippedItemsProvider.overrideWith((ref) async => equipped),
            shopItemsProvider.overrideWith((ref) async => shopTestItems),
            outfitsProvider.overrideWith((ref) async => shopTestOutfits),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: OutfitMascot(
                mood: MascotMood.happy,
                size: 160,
                outfit: previewOutfit,
                accessories: previewAccessories,
              ),
            ),
          ),
        ),
      );
      for (var i = 0; i < 6; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(tester.takeException(), isNull);
    }

    testWidgets('đã trang bị bộ nguyên con: kính/khăn đang đeo không vẽ',
        (tester) async {
      await pumpMascot(tester, equipped: {
        'outfit_reindeer',
        'goggles_dive',
        'scarf_red',
        'hat_captain',
      });
      expect(accessoryOnMascot('goggles_dive'), findsNothing);
      expect(accessoryOnMascot('scarf_red'), findsNothing);
      expect(accessoryOnMascot('hat_captain'), findsNothing);
    });

    testWidgets('đổi lại bộ thường: phụ kiện đang trang bị hiện lại',
        (tester) async {
      await pumpMascot(tester, equipped: {
        'outfit_voyage',
        'goggles_dive',
        'scarf_red',
      });
      expect(accessoryOnMascot('goggles_dive'), findsOneWidget);
      expect(accessoryOnMascot('scarf_red'), findsOneWidget);
    });

    testWidgets('xem trước bộ nguyên con trên sân khấu cũng cởi phụ kiện',
        (tester) async {
      await pumpMascot(
        tester,
        equipped: {'outfit_voyage', 'goggles_dive', 'scarf_red'},
        previewOutfit: outfit('snow_princess'),
        previewAccessories: [item('goggles_dive'), item('scarf_red')],
      );
      expect(accessoryOnMascot('goggles_dive'), findsNothing);
      expect(accessoryOnMascot('scarf_red'), findsNothing);
    });

    testWidgets('xem trước bộ thường: phụ kiện xem trước vẫn vẽ',
        (tester) async {
      await pumpMascot(
        tester,
        equipped: {'outfit_reindeer', 'goggles_dive'},
        previewOutfit: outfit('voyage'),
        previewAccessories: [item('goggles_dive')],
      );
      expect(accessoryOnMascot('goggles_dive'), findsOneWidget);
    });
  });

  group('migration v27 → v28 chuyển sở hữu mũ cũ thành bộ', () {
    TestWidgetsFlutterBinding.ensureInitialized();
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;

    late Directory tempDir;
    late AppDatabase appDb;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('reindeer_db_test');
      appDb = AppDatabase.instance;
    });

    tearDown(() async {
      await appDb.close();
      AppDatabase.testDatabasePath = null;
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
    });

    test('đã mua/đang đội mũ → sở hữu bộ, mũ bị gỡ, đồ khác giữ nguyên',
        () async {
      final v27Path = '${tempDir.path}/v27.db';
      final v27 = await openDatabase(
        v27Path,
        version: 27,
        onCreate: (db, version) async {
          await db.execute('''
            CREATE TABLE settings(
              id INTEGER PRIMARY KEY,
              sound_on INTEGER NOT NULL DEFAULT 1,
              tip_read_seconds INTEGER NOT NULL DEFAULT -1
            )''');
          await db.insert('settings', {'id': 1, 'sound_on': 1});
          await db.execute('''
            CREATE TABLE owned_items(
              profile_id INTEGER NOT NULL,
              item_id TEXT NOT NULL,
              equipped INTEGER NOT NULL DEFAULT 0,
              acquired_at INTEGER,
              PRIMARY KEY (profile_id, item_id))''');
          // Hồ sơ 1: đang đội mũ tuần lộc + kính lặn, mặc Du lịch biển.
          await db.insert('owned_items', {
            'profile_id': 1,
            'item_id': 'hat_reindeer',
            'equipped': 1,
            'acquired_at': 100,
          });
          await db.insert('owned_items', {
            'profile_id': 1,
            'item_id': 'goggles_dive',
            'equipped': 1,
            'acquired_at': 101,
          });
          await db.insert('owned_items', {
            'profile_id': 1,
            'item_id': 'outfit_voyage',
            'equipped': 1,
            'acquired_at': 102,
          });
          // Hồ sơ 2: đã mua mũ (không đội) và đã có sẵn bộ tuần lộc.
          await db.insert('owned_items', {
            'profile_id': 2,
            'item_id': 'hat_reindeer',
            'equipped': 0,
            'acquired_at': 200,
          });
          await db.insert('owned_items', {
            'profile_id': 2,
            'item_id': 'outfit_reindeer',
            'equipped': 0,
            'acquired_at': 201,
          });
        },
      );
      await v27.close();

      AppDatabase.testDatabasePath = v27Path;
      final upgraded = await appDb.db;
      expect(await upgraded.getVersion(), 31); // v31: question_exposure + answer_log.reserve_id (câu dự phòng)

      appDb.activeProfileId = 1;
      expect(await appDb.ownedItemIds(),
          {'outfit_reindeer', 'goggles_dive', 'outfit_voyage'});
      // Mũ bị gỡ; bộ mới chỉ sở hữu, không tự mặc thay bộ đang mặc;
      // kính + bộ thường đang trang bị giữ nguyên.
      expect(await appDb.equippedItemIds(),
          {'goggles_dive', 'outfit_voyage'});

      appDb.activeProfileId = 2;
      expect(await appDb.ownedItemIds(), {'outfit_reindeer'});
      expect(await appDb.equippedItemIds(), isEmpty);
    });
  });
}
