// Gating item shop theo event Noel + catalog 6 item Noel.
// Logic thuần (event_shop_logic) + parse trường `event` ở 4 model
// + đối chiếu file config thật trên đĩa.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/map/companion_logic.dart';
import 'package:toan_lop_5/game/map/map_theme_logic.dart';
import 'package:toan_lop_5/game/mascot/outfits.dart';
import 'package:toan_lop_5/game/minigame/event_logic.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';
import 'package:toan_lop_5/providers/app_providers.dart' show MascotMood;
import 'package:toan_lop_5/services/event_shop_logic.dart';

void main() {
  group('noelEventActive', () {
    test('chỉ mở khi theme có sceneSuffix mùa đông', () {
      expect(noelEventActive(const EventTheme()), isFalse);
      expect(
          noelEventActive(const EventTheme(sceneSuffix: '_winter')), isTrue);
      expect(noelEventActive(const EventTheme(sceneSuffix: '')), isFalse);
      // Event khác (có nhạc/tuyết nhưng không có hậu tố nền) → không
      // tính là Noel (icon + shop Noel theo đúng hậu tố nền).
      expect(
          noelEventActive(
              const EventTheme(music: 'x.ogg', snowfall: true)),
          isFalse);
    });
  });

  group('eventShopItemVisible', () {
    test('item thường luôn hiện', () {
      expect(
          eventShopItemVisible(null,
              eventActive: false, owned: false),
          isTrue);
      expect(
          eventShopItemVisible('',
              eventActive: false, owned: false),
          isTrue);
    });

    test('item Noel: mở thì hiện, đóng thì ẩn, đã mua thì giữ', () {
      expect(
          eventShopItemVisible('noel',
              eventActive: true, owned: false),
          isTrue);
      expect(
          eventShopItemVisible('noel',
              eventActive: false, owned: false),
          isFalse);
      expect(
          eventShopItemVisible('noel',
              eventActive: false, owned: true),
          isTrue);
    });
  });

  group('formatEventEndShort', () {
    test('2026-12-26 → 26/12; sai định dạng → rỗng', () {
      expect(formatEventEndShort('2026-12-26'), '26/12');
      expect(formatEventEndShort('2026-01-05'), '5/1');
      expect(formatEventEndShort(''), '');
      expect(formatEventEndShort('26/12/2026'), '');
      expect(formatEventEndShort('2026-13-01'), '');
      expect(formatEventEndShort('2026-12-32'), '');
    });
  });

  group('parse trường event ở 4 model', () {
    test('ShopItem/Outfit/MapTheme/Companion đọc event, thiếu → null', () {
      final item = parseShopItems({
        'items': [
          {
            'id': 'hat_noel_sample',
            'name': 'Mũ Noel mẫu',
            'slot': 'hat',
            'price': 90,
            'asset': 'assets/images/items/hat_noel_sample.webp',
            'anchor': {'x': 0.5, 'y': -0.21, 'scale': 0.48},
            'event': 'noel',
          },
          {
            'id': 'hat_captain',
            'name': 'Mũ thuyền trưởng',
            'slot': 'hat',
            'price': 40,
            'asset': 'assets/images/items/hat_captain.webp',
            'anchor': {'x': 0.5, 'y': -0.21, 'scale': 0.48},
          },
        ],
      });
      expect(item[0].event, 'noel');
      expect(item[1].event, isNull);

      final outfits = parseOutfits({
        'outfits': [
          {
            'id': 'snow_princess',
            'name': 'Công chúa tuyết',
            'parts': [],
            'price': 280,
            'rarity': 'rare',
            'emote': 'cheer',
            'gender': 'girl',
            'event': 'noel',
          },
        ],
      });
      expect(outfits.single.event, 'noel');

      final themes = parseMapThemes({
        'themes': [
          {
            'id': 'noel_night',
            'name': 'Đêm Noel',
            'desc': '',
            'price': 250,
            'event': 'noel',
          },
        ],
      });
      expect(themes.single.event, 'noel');

      final companions = parseCompanions({
        'companions': [
          {
            'id': 'reindeer',
            'name': 'Tuần lộc',
            'desc': '',
            'kind': 'fly',
            'prices': [90, 200, 400],
            'images': ['companion_reindeer.webp'],
            'event': 'noel',
          },
        ],
      });
      expect(companions.single.event, 'noel');
      expect(companions.single.kind, CompanionKind.fly);
    });
  });

  group('catalog Noel thật trên đĩa (4 file config)', () {
    late List<ShopItem> items;
    late List<Outfit> outfits;
    late List<MapTheme> themes;
    late List<Companion> companions;

    setUpAll(() {
      items = parseShopItems(jsonDecode(
              File('assets/config/shop_items.json').readAsStringSync())
          as Map<String, dynamic>);
      outfits = parseOutfits(jsonDecode(
              File('assets/config/outfits.json').readAsStringSync())
          as Map<String, dynamic>);
      themes = parseMapThemes(jsonDecode(
              File('assets/config/map_themes.json').readAsStringSync())
          as Map<String, dynamic>);
      companions = parseCompanions(jsonDecode(
              File('assets/config/companions.json').readAsStringSync())
          as Map<String, dynamic>);
    });

    test('đủ 6 item Noel, đúng giá + giới tính + loại', () {
      final outfit = outfits.singleWhere((o) => o.id == 'snow_princess');
      expect(outfit.event, 'noel');
      expect(outfit.name, 'Công chúa tuyết');
      expect(outfit.price, 280);
      expect(outfit.gender, 'girl');
      expect(outfit.rarity, 'rare');
      expect(outfit.assetFor(MascotMood.happy),
          'assets/images/outfits/outfit_snow_princess_happy.webp');
      expect(outfit.assetFor(MascotMood.sad),
          'assets/images/outfits/outfit_snow_princess_sad.webp');
    });

    test('bộ Cáo tuần lộc thay Mũ tuần lộc: đúng giá/event/giới tính', () {
      // Anh chốt 08/12/2026: mũ riêng xấu, chuyển thành bộ
      // nguyên con, không bán mũ riêng nữa.
      expect(items.where((i) => i.id == 'hat_reindeer'), isEmpty);
      final reindeer = outfits.singleWhere((o) => o.id == 'reindeer');
      expect(reindeer.name, 'Cáo tuần lộc');
      expect(reindeer.price, 180);
      expect(reindeer.rarity, 'common');
      expect(reindeer.gender, 'all');
      expect(reindeer.event, 'noel');
      expect(reindeer.parts, isEmpty);
      expect(reindeer.isFullBody, isTrue);
      expect(reindeer.ownedId, 'outfit_reindeer');
      expect(reindeer.assetFor(MascotMood.happy),
          'assets/images/outfits/outfit_reindeer_happy.webp');
    });

    test('món lẻ Noel: thuyền/cờ đúng slot + giá', () {
      final boat = items.singleWhere((i) => i.id == 'boat_sleigh');
      expect(boat.event, 'noel');
      expect(boat.slot, 'boat');
      expect(boat.price, 350);
      expect(boat.asset, 'assets/images/items/boat_sleigh.webp');
      final flag = items.singleWhere((i) => i.id == 'flag_tree');
      expect(flag.event, 'noel');
      expect(flag.slot, 'flag');
      expect(flag.price, 80);
      expect(flag.asset, 'assets/images/items/flag_tree.webp');
    });

    test('chủ đề Đêm Noel vẽ bằng code (không cần ảnh), 250 xu', () {
      final theme = themes.singleWhere((t) => t.id == 'noel_night');
      expect(theme.event, 'noel');
      expect(theme.name, 'Đêm Noel');
      expect(theme.price, 250);
    });

    test('tuần lộc bay 3 cấp 90/200/400, ảnh theo cấp', () {
      final c = companions.singleWhere((c) => c.id == 'reindeer');
      expect(c.event, 'noel');
      expect(c.kind, CompanionKind.fly);
      expect(c.prices, [90, 200, 400]);
      expect(c.images, [
        'companion_reindeer.webp',
        'reindeer_bell.webp',
        'reindeer_wreath.webp',
      ]);
      expect(c.assetForLevel(1),
          'assets/images/companions/companion_reindeer.webp');
      expect(c.assetForLevel(2),
          'assets/images/companions/reindeer_bell.webp');
      expect(c.assetForLevel(3),
          'assets/images/companions/reindeer_wreath.webp');
    });

    test('không trùng id với item cũ (kể cả ownedId trang phục)', () {
      final ids = <String>{
        for (final i in items) i.id,
        for (final o in outfits) o.ownedId,
        for (final t in themes) t.id,
        for (final c in companions) c.id,
      };
      // 14 món lẻ + 18 bộ + 4 chủ đề + 4 bạn = 40 id duy nhất.
      expect(ids, hasLength(40));
      expect(ids, containsAll([
        'outfit_reindeer',
        'boat_sleigh',
        'flag_tree',
        'outfit_snow_princess',
        'noel_night',
        'reindeer',
      ]));
    });

    test('art Noel đã đủ trên đĩa, kèm .b64 cho CI', () {
      final art = <String>{
        for (final mood in ['happy', 'neutral', 'sad', 'think'])
          'assets/images/outfits/outfit_snow_princess_$mood.webp',
        for (final mood in ['happy', 'neutral', 'sad', 'think'])
          'assets/images/outfits/outfit_reindeer_$mood.webp',
        'assets/images/items/boat_sleigh.webp',
        'assets/images/items/flag_tree.webp',
        'assets/images/companions/companion_reindeer.webp',
        'assets/images/companions/reindeer_bell.webp',
        'assets/images/companions/reindeer_wreath.webp',
      };
      final missing = <String>{
        for (final p in art) ...[
          if (!File(p).existsSync()) p,
          if (!File('$p.b64').existsSync()) '$p.b64',
        ],
      };
      expect(missing, isEmpty);
    });
  });
}
