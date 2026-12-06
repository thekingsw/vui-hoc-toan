// Test DB thật (sqflite_common_ffi) cho tập vật phẩm cửa hàng đã
// xem (bảng shop_seen, v25): chưa gieo → rỗng; đánh dấu đã xem →
// đọc lại đúng; đánh dấu lại là idempotent; tách theo hồ sơ.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/shop_new_logic.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late AppDatabase appDb;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('shop_seen_db_test');
    AppDatabase.testDatabasePath = '${tempDir.path}/test.db';
    appDb = AppDatabase.instance;
    appDb.activeProfileId = 1;
    await appDb.db;
    final id = await appDb.createProfile(name: 'Bé', grade: 5, gender: 'boy');
    appDb.activeProfileId = id;
  });

  tearDown(() async {
    await appDb.close();
    AppDatabase.testDatabasePath = null;
    if (await tempDir.exists()) {
      await tempDir.delete(recursive: true);
    }
  });

  test('chưa vào cửa hàng: đã xem rỗng, không có món mới', () async {
    expect(await appDb.seenShopItemIds(), isEmpty);
    expect(newShopItemIds({'a', 'b'}, await appDb.seenShopItemIds()),
        isEmpty);
  });

  test('đánh dấu đã xem rồi đọc lại đúng, lặp lại không lỗi', () async {
    await appDb.markShopItemsSeen(['a', 'b']);
    expect(await appDb.seenShopItemIds(), {'a', 'b'});
    await appDb.markShopItemsSeen(['a', 'b', 'c']);
    expect(await appDb.seenShopItemIds(), {'a', 'b', 'c'});
    // Đợt cập nhật thêm món d → món mới là d.
    expect(newShopItemIds({'a', 'b', 'c', 'd'}, await appDb.seenShopItemIds()),
        {'d'});
  });

  test('tập đã xem tách theo hồ sơ', () async {
    await appDb.markShopItemsSeen(['a']);
    final id2 =
        await appDb.createProfile(name: 'Bé hai', grade: 3, gender: 'girl');
    appDb.activeProfileId = id2;
    expect(await appDb.seenShopItemIds(), isEmpty);
  });
}
