import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/mascot/emote_logic.dart';
import 'package:toan_lop_5/game/mascot/outfits.dart';
import 'package:toan_lop_5/game/shop/loadout.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';

void main() {
  const captain = Outfit(
    id: 'captain',
    name: 'Thuyền trưởng',
    parts: ['hat_captain', 'cape_blue'],
    price: 220,
    rarity: 'rare',
    emote: Emote.cheer,
  );
  ShopItem item(String id, String slot) => ShopItem(
        id: id,
        name: id,
        slot: slot,
        price: 0,
        asset: 'assets/images/items/$id.webp',
        anchorX: 0.5,
        anchorY: 0.5,
        anchorScale: 1,
      );
  final boatGold = item('boat_gold', 'boat');
  final flagSpecial = item('flag_special', 'flag');

  test('equippedLoadout trả về cả ba phần', () {
    final l = equippedLoadout(
      {'outfit_captain', 'boat_gold', 'flag_special'},
      [captain],
      [boatGold, flagSpecial],
    );
    expect(l.outfit.id, 'captain');
    expect(l.boat?.id, 'boat_gold');
    expect(l.flag?.id, 'flag_special');
  });

  test('withBoat không đụng outfit và flag; withOutfit không đụng thuyền', () {
    final base = Loadout(outfit: captain, flag: flagSpecial);
    final withBoat = base.withBoat(boatGold);
    expect(withBoat.outfit.id, 'captain');
    expect(withBoat.flag?.id, 'flag_special');
    expect(withBoat.boat?.id, 'boat_gold');
    final withOutfit = withBoat.withOutfit(noneOutfit);
    expect(withOutfit.boat?.id, 'boat_gold');
    expect(withOutfit.flag?.id, 'flag_special');
  });

  test('chưa mặc gì thì outfit none, thuyền/cờ null', () {
    final l = equippedLoadout({}, [captain], [boatGold]);
    expect(l.outfit.id, 'none');
    expect(l.boat, isNull);
    expect(l.flag, isNull);
  });
}
