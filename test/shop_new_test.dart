import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/shop_new_logic.dart';

void main() {
  group('newShopItemIds', () {
    test('món có trong danh mục mà chưa xem là mới', () {
      expect(
        newShopItemIds({'a', 'b', 'c'}, {'a', 'b'}),
        {'c'},
      );
    });

    test('đã xem hết thì không có món mới', () {
      expect(newShopItemIds({'a', 'b'}, {'a', 'b', 'x'}), isEmpty);
    });

    test('chưa gieo (đã xem rỗng) thì không coi là mới', () {
      expect(newShopItemIds({'a', 'b'}, const {}), isEmpty);
    });

    test('danh mục rỗng thì không có món mới', () {
      expect(newShopItemIds(const {}, {'a'}), isEmpty);
    });
  });
}
