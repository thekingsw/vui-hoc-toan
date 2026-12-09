// Dữ liệu giả cho test màn Cửa hàng thật (ShopScreen): danh mục
// đọc từ assets/config trên đĩa (đúng dữ liệu app), trạng thái bé
// theo ảnh mock phương án C anh duyệt 08/12 — 149 xu, mặc Du lịch
// biển + thuyền vàng + mũ thuyền trưởng + khăn đỏ đang đeo, ước mơ Ngầu
// lòi (còn 51 xu), event Noel mở
// đến 2/1, chưa xem món nào nên mọi thẻ đều có nhãn «Mới».
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:toan_lop_5/game/map/companion_logic.dart';
import 'package:toan_lop_5/game/map/map_theme_logic.dart';
import 'package:toan_lop_5/game/mascot/outfit_mascot.dart';
import 'package:toan_lop_5/game/mascot/outfits.dart';
import 'package:toan_lop_5/game/minigame/event_logic.dart';
import 'package:toan_lop_5/game/minigame/noel_logic.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';
import 'package:toan_lop_5/providers/app_providers.dart';
import 'package:toan_lop_5/services/avatar_logic.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/profile_logic.dart';
import 'package:toan_lop_5/services/sound_service.dart';

Map<String, dynamic> _config(String name) =>
    jsonDecode(File('assets/config/$name').readAsStringSync())
        as Map<String, dynamic>;

final shopTestOutfits = parseOutfits(_config('outfits.json'));
final shopTestItems = parseShopItems(_config('shop_items.json'));
final shopTestThemes = parseMapThemes(_config('map_themes.json'));
final shopTestCompanions = parseCompanions(_config('companions.json'));
final shopTestAvatars = parseAvatars(_config('avatars.json'));

const shopTestOwned = {
  'outfit_voyage',
  'boat_gold',
  'hat_captain',
  'scarf_red',
};

/// 6 món Noel là món «Mới» (bé chưa xem); còn lại đã xem hết —
/// seen rỗng hẳn thì logic coi là lần đầu vào shop, không món
/// nào mới.
const shopTestNewIds = {
  'outfit_snow_princess',
  'boat_sleigh',
  'flag_tree',
  'outfit_reindeer',
  'noel_night',
  'reindeer',
};

final shopTestCatalogIds = <String>{
  for (final i in shopTestItems) i.id,
  for (final o in shopTestOutfits) o.ownedId,
  for (final t in shopTestThemes) t.id,
  for (final c in shopTestCompanions) c.id,
  for (final a in shopTestAvatars) a.ownedId,
};

class ShopFakeDb implements AppDatabase {
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();

  @override
  Future<Set<String>> ownedItemIds() async => shopTestOwned;

  @override
  Future<Set<String>> equippedItemIds() async => shopTestOwned;

  @override
  Future<Set<String>> seenShopItemIds() async =>
      shopTestCatalogIds.difference(shopTestNewIds);

  @override
  Future<void> markShopItemsSeen(Iterable<String> itemIds) async {}

  @override
  Future<void> grantItem(String itemId) async {}
}

class ShopFakeSound implements SoundService {
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}

/// Override đầy đủ để dựng ShopScreen thật trong test (không chạm
/// DB/âm thanh thật, danh mục là dữ liệu thật trên đĩa).
List<Override> shopTestOverrides() => [
      databaseProvider.overrideWithValue(ShopFakeDb()),
      soundServiceProvider.overrideWithValue(ShopFakeSound()),
      coinsProvider.overrideWith((ref) async => 149),
      activeProfileProvider.overrideWith((ref) async => const ChildProfile(
          id: 1, name: 'Q', grade: 3, gender: genderGirl, createdAt: 0)),
      eventThemeProvider.overrideWith(
          (ref) async => const EventTheme(sceneSuffix: '_winter')),
      eventSeasonProvider.overrideWith((ref) async => const SeasonConfig(
            enabled: true,
            id: 'noel_2026',
            name: 'Noel',
            startDate: '2026-12-05',
            endDate: '2027-01-02',
          )),
      ownedItemsProvider.overrideWith((ref) async => shopTestOwned),
      equippedItemsProvider.overrideWith((ref) async => shopTestOwned),
      outfitsProvider.overrideWith((ref) async => shopTestOutfits),
      shopItemsProvider.overrideWith((ref) async => shopTestItems),
      islandProgressProvider
          .overrideWith((ref) async => const <String, IslandProgress>{}),
      mapThemesProvider.overrideWith((ref) async => shopTestThemes),
      mapThemeIdProvider.overrideWith((ref) async => null),
      companionDefsProvider.overrideWith((ref) async => shopTestCompanions),
      companionLevelsProvider
          .overrideWith((ref) async => const <String, int>{}),
      activeCompanionIdProvider.overrideWith((ref) async => null),
      avatarDefsProvider.overrideWith((ref) async => shopTestAvatars),
      profileAvatarIdProvider.overrideWith((ref) async => null),
      wishItemProvider.overrideWith((ref) async => 'outfit_cool'),
      shopCatalogIdsProvider.overrideWith((ref) async => shopTestCatalogIds),
    ];
