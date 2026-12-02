// Test DB thật (sqflite_common_ffi) cho trạng thái «đã xem» của huy hiệu:
// trao huy hiệu → unseenBadgeCount > 0 → markBadgesSeen → về 0.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:toan_lop_5/screens/collection_screen.dart'
    show loadUnseenAndMarkSeen;
import 'package:toan_lop_5/services/badge_logic.dart';
import 'package:toan_lop_5/services/database_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Directory tempDir;
  late AppDatabase appDb;

  setUp(() async {
    tempDir = await Directory.systemTemp.createTemp('badge_seen_db_test');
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

  test('trao huy hiệu → chưa xem; markBadgesSeen → đã xem hết', () async {
    expect(await appDb.unseenBadgeCount(), 0);

    expect(await appDb.awardBadge('saver:1'), isTrue);
    expect(await appDb.awardBadge('skill:so_tu_nhien:1'), isTrue);
    // Trao lại cùng huy hiệu là idempotent, không tạo thêm hàng chưa xem.
    expect(await appDb.awardBadge('saver:1'), isFalse);

    expect(await appDb.unseenBadgeCount(), 2);
    final rows = await appDb.badges();
    expect(unseenBadgeIds(rows), {'saver:1', 'skill:so_tu_nhien:1'});

    await appDb.markBadgesSeen();

    expect(await appDb.unseenBadgeCount(), 0);
    expect(unseenBadgeIds(await appDb.badges()), isEmpty);
    // Huy hiệu vẫn còn trong bộ sưu tập, chỉ đổi trạng thái đã xem.
    expect(await appDb.earnedBadgeIds(),
        {'saver:1', 'skill:so_tu_nhien:1'});
  });

  test('huy hiệu mới trao sau khi đã xem hết lại chưa xem', () async {
    await appDb.awardBadge('saver:1');
    await appDb.markBadgesSeen();
    expect(await appDb.unseenBadgeCount(), 0);

    await appDb.awardBadge('builder:1');
    expect(await appDb.unseenBadgeCount(), 1);
    expect(unseenBadgeIds(await appDb.badges()), {'builder:1'});
  });

  test('loadUnseenAndMarkSeen: trả id chưa xem + đánh dấu đã xem hết',
      () async {
    await appDb.awardBadge('saver:1');
    await appDb.awardBadge('builder:1');
    await appDb.markBadgesSeen();
    await appDb.awardBadge('stars:on_tap_bo_sung');

    // Mở màn Bộ sưu tập: lấy danh sách chưa xem để gắn dấu «Mới»...
    final unseen = await loadUnseenAndMarkSeen(appDb);
    expect(unseen, {'stars:on_tap_bo_sung'});
    // ...rồi chấm đỏ ở menu «Thêm» tắt (unseenBadgeCount về 0).
    expect(await appDb.unseenBadgeCount(), 0);

    // Mở lần nữa: không còn huy hiệu nào chưa xem.
    expect(await loadUnseenAndMarkSeen(appDb), isEmpty);
  });
}
