import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/shop/shop_items.dart';

void main() {
  group('parseShopItems — unlock_island', () {
    test('đọc unlock_island khi có', () {
      final items = parseShopItems({
        'items': [
          {
            'id': 'boat_ghost',
            'name': 'Tàu ma',
            'slot': 'boat',
            'price': 400,
            'asset': 'assets/images/items/boat_ghost.webp',
            'anchor': {'x': 0.5, 'y': 0.5, 'scale': 1.0},
            'ride': {'cx': 0.51, 'hullY': 0.703, 'k': 0.56, 'feet': 0.8},
            'unlock_island': 'on_tap_hk1',
          },
        ],
      });
      expect(items, hasLength(1));
      expect(items.first.unlockIsland, 'on_tap_hk1');
      expect(items.first.price, 400);
      expect(items.first.rideHullY, closeTo(0.703, 1e-9));
    });

    test('không có unlock_island thì null (mua tự do)', () {
      final items = parseShopItems({
        'items': [
          {
            'id': 'boat_wood',
            'name': 'Thuyền gỗ',
            'slot': 'boat',
            'price': 0,
            'asset': 'assets/images/items/boat_wood.webp',
            'anchor': {'x': 0.5, 'y': 0.5, 'scale': 1.0},
          },
        ],
      });
      expect(items.first.unlockIsland, isNull);
    });
  });
}
