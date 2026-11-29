import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/mascot/emote_logic.dart';
import 'package:toan_lop_5/game/mascot/outfits.dart';
import 'package:toan_lop_5/providers/app_providers.dart';

void main() {
  const captain = Outfit(
    id: 'captain',
    name: 'Thuyền trưởng',
    parts: ['hat_captain', 'cape_blue'],
    price: 220,
    rarity: 'rare',
    emote: Emote.cheer,
  );
  const cool = Outfit(
    id: 'cool',
    name: 'Ngầu lòi',
    parts: ['glasses_sun', 'cape_blue'],
    price: 200,
    rarity: 'rare',
    emote: Emote.cool,
  );
  const prices = {'hat_captain': 40, 'cape_blue': 120, 'glasses_sun': 60};

  group('outfitPriceFor', () {
    test('có mũ + áo choàng thì Thuyền trưởng giảm đủ 160', () {
      expect(outfitPriceFor(captain, {'hat_captain', 'cape_blue'}, prices), 60);
    });

    test('có kính râm thì Ngầu lòi giảm đúng giá kính', () {
      expect(outfitPriceFor(cool, {'glasses_sun'}, prices), 140);
    });

    test('không có món nào thì giá gốc, không âm', () {
      expect(outfitPriceFor(captain, {}, prices), 220);
      expect(outfitPriceFor(cool, {'glasses_sun', 'cape_blue'}, prices), 20);
    });
  });

  group('giftedOutfits', () {
    test('đủ mọi món thì được tặng bộ', () {
      final got = giftedOutfits(
          [captain, cool], {'hat_captain', 'cape_blue', 'glasses_sun'});
      expect(got.map((o) => o.id), containsAll(['captain', 'cool']));
    });

    test('thiếu một món thì không tặng; đã có bộ thì không tặng lại', () {
      expect(giftedOutfits([captain], {'hat_captain'}), isEmpty);
      expect(
          giftedOutfits([captain],
              {'hat_captain', 'cape_blue', 'outfit_captain'}),
          isEmpty);
    });
  });

  test('assetFor theo dáng', () {
    expect(captain.assetFor(MascotMood.happy),
        'assets/images/outfits/outfit_captain_happy.webp');
    expect(captain.assetFor(MascotMood.excited),
        'assets/images/outfits/outfit_captain_happy.webp');
    expect(captain.assetFor(MascotMood.sad),
        'assets/images/outfits/outfit_captain_sad.webp');
  });
}
