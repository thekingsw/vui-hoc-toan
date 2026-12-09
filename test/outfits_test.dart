// Trang phục + lọc theo giới tính hồ sơ (Đợt 4 bước 3).
import 'dart:convert';
import 'dart:io';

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

  group('parseOutfits — gender', () {
    Map<String, dynamic> entry(String id, Object? gender) => {
          'id': id,
          'name': id,
          'parts': <String>[],
          'price': 100,
          'rarity': 'common',
          'emote': 'cheer',
          if (gender != null) 'gender': gender,
        };

    test('girl/boy giữ nguyên; thiếu hoặc lạ → all', () {
      final got = parseOutfits({
        'outfits': [
          entry('a', 'girl'),
          entry('b', 'boy'),
          entry('c', 'all'),
          entry('d', null),
          entry('e', 'xyz'),
        ],
      });
      expect(got.map((o) => o.gender), ['girl', 'boy', 'all', 'all', 'all']);
    });

    test('normalizeOutfitGender: chỉ boy/girl giữ nguyên', () {
      expect(normalizeOutfitGender('boy'), 'boy');
      expect(normalizeOutfitGender('girl'), 'girl');
      expect(normalizeOutfitGender('all'), 'all');
      expect(normalizeOutfitGender(null), 'all');
      expect(normalizeOutfitGender(''), 'all');
    });
  });

  group('outfitsForGender', () {
    Outfit make(String id, String gender) => Outfit(
          id: id,
          name: id,
          parts: const [],
          price: 100,
          rarity: 'common',
          emote: Emote.cheer,
          gender: gender,
        );
    final all = [
      make('voyage', 'all'),
      make('princess', 'girl'),
      make('halloween', 'boy'),
    ];

    test('bé gái thấy bộ chung + bộ nữ, không thấy bộ nam', () {
      expect(outfitsForGender(all, 'girl').map((o) => o.id),
          ['voyage', 'princess']);
    });

    test('bé trai thấy bộ chung + bộ nam, không thấy bộ nữ', () {
      expect(outfitsForGender(all, 'boy').map((o) => o.id),
          ['voyage', 'halloween']);
    });

    test('giới tính lạ chỉ thấy bộ chung; outfitVisibleForGender khớp', () {
      expect(outfitsForGender(all, 'xyz').map((o) => o.id), ['voyage']);
      expect(outfitVisibleForGender(all[0], 'boy'), isTrue);
      expect(outfitVisibleForGender(all[1], 'boy'), isFalse);
      expect(outfitVisibleForGender(all[2], 'girl'), isFalse);
    });
  });

  group('outfits.json thật', () {
    final outfits = parseOutfits(jsonDecode(
            File('assets/config/outfits.json').readAsStringSync())
        as Map<String, dynamic>);

    test('đủ 18 bộ: 7 chung + 9 nữ + 2 nam, giá trong thang 120–450', () {
      expect(outfits, hasLength(18));
      expect(outfits.where((o) => o.gender == 'all'), hasLength(7));
      expect(outfits.where((o) => o.gender == 'girl'), hasLength(9));
      expect(outfits.where((o) => o.gender == 'boy'), hasLength(2));
      for (final o in outfits) {
        expect(o.price, inInclusiveRange(120, 450), reason: o.id);
        expect(o.name, isNotEmpty, reason: o.id);
      }
    });

    test('hồ sơ girl thấy 16 bộ (không có 2 bộ nam), boy thấy 9 bộ', () {
      final girl = outfitsForGender(outfits, 'girl');
      expect(girl, hasLength(16));
      expect(girl.every((o) => o.gender != 'boy'), isTrue);
      expect(girl.map((o) => o.id),
          isNot(contains('halloween')));
      expect(girl.map((o) => o.id), isNot(contains('christmas')));
      expect(girl.map((o) => o.id), contains('snow_princess'));
      final boy = outfitsForGender(outfits, 'boy');
      expect(boy, hasLength(9));
      expect(boy.map((o) => o.id), containsAll(['halloween', 'christmas']));
      expect(boy.every((o) => o.gender != 'girl'), isTrue);
      for (final id in [
        'princess',
        'mermaid',
        'gprincess',
        'witch',
        'catpink',
        'explorer_g',
        'sailor',
        'devil',
      ]) {
        expect(boy.map((o) => o.id), isNot(contains(id)), reason: id);
      }
    });

    test('mọi bộ có đủ 4 ảnh dáng + bản .b64 (trừ bộ event chờ art)', () {
      // Art bộ event (Noel) vẽ sau, đi qua gói asset v4 — test này
      // chỉ bắt buộc file với bộ bán quanh năm; danh sách art chờ
      // được theo dõi tường minh ở event_shop_logic_test.dart.
      final pending = <String>{};
      for (final o in outfits) {
        for (final mood in MascotMood.values) {
          final path = o.assetFor(mood);
          if (o.event != null) {
            pending.add(path);
            pending.add('$path.b64');
            continue;
          }
          expect(File(path).existsSync(), isTrue, reason: path);
          expect(File('$path.b64').existsSync(), isTrue, reason: '$path.b64');
        }
      }
      expect(pending, {
        for (final mood in ['happy', 'neutral', 'sad', 'think']) ...[
          'assets/images/outfits/outfit_snow_princess_$mood.webp',
          'assets/images/outfits/outfit_snow_princess_$mood.webp.b64',
          'assets/images/outfits/outfit_reindeer_$mood.webp',
          'assets/images/outfits/outfit_reindeer_$mood.webp.b64',
        ],
      });
    });
  });
}
