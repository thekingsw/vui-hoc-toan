// Hồi quy lỗi HomeScreen.dispose dùng ref sau khi widget đã bị
// dispose (chỉ lộ trong widget test): dispose gọi _exitTrial +
// stopWaves/stopMusic qua ref. Nay HomeScreen lưu ProviderContainer
// lúc còn mounted (didChangeDependencies) và dùng container đó
// trong dispose. Test dựng HomeScreen thật (nhánh màn chờ tải khi
// chưa có đảo), đặt trạng thái xem thử, rồi gỡ màn hình khỏi cây
// và kiểm tra: không ném lỗi, xem thử đã thoát, nhạc/sóng đã dừng.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'test_asset_cache.dart';
import 'package:toan_lop_5/game/minigame/event_logic.dart';
import 'package:toan_lop_5/providers/app_providers.dart';
import 'package:toan_lop_5/screens/home_screen.dart';
import 'package:toan_lop_5/services/database_service.dart';
import 'package:toan_lop_5/services/quest_logic.dart';
import 'package:toan_lop_5/services/quest_service.dart';
import 'package:toan_lop_5/services/sound_service.dart';

class FakeDb implements AppDatabase {
  @override
  dynamic noSuchMethod(Invocation i) => Future<void>.value();
}

class FakeSound implements SoundService {
  final List<String> calls = [];

  @override
  void setEventMusic(String? assetPath) => calls.add('setEventMusic');

  @override
  dynamic noSuchMethod(Invocation i) {
    calls.add('${i.memberName}');
    return Future<void>.value();
  }
}

class FakeQuest extends QuestService {
  FakeQuest(super.db);

  @override
  Future<List<QuestView>> todayQuests() async => const [];

  @override
  int? consumeMilestone() => null;
}

void main() {
  setUpAll(useDiskAssets);
  testWidgets('HomeScreen dispose: thoát xem thử + dừng nhạc, không lỗi ref',
      (tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final fakeDb = FakeDb();
    final fakeSound = FakeSound();
    final overrides = [
      databaseProvider.overrideWithValue(fakeDb),
      soundServiceProvider.overrideWithValue(fakeSound),
      questServiceProvider.overrideWithValue(FakeQuest(fakeDb)),
      eventThemeProvider.overrideWith((ref) async => const EventTheme()),
      activeProfileProvider.overrideWith((ref) async => null),
      avatarDefsProvider.overrideWith((ref) async => const []),
      profileAvatarIdProvider.overrideWith((ref) async => null),
      ownedItemsProvider.overrideWith((ref) async => <String>{}),
      islandsProvider.overrideWith((ref) async => const {}),
      islandProgressProvider.overrideWith((ref) async => const {}),
      coinsProvider.overrideWith((ref) async => 0),
      streakProvider.overrideWith((ref) async => const StreakState()),
      todayQuestsProvider.overrideWith((ref) async => const []),
      unopenedBottleProvider.overrideWith((ref) async => 0),
      unseenBadgeProvider.overrideWith((ref) async => 0),
      // Màn hình chính từ 1.27.11 đọc newShopItemsProvider (chấm đỏ
      // món mới ở dock Cửa hàng) — FakeDb trả Future<void> cho mọi
      // lời gọi nên phải ghi đè, nếu không seenShopItemIds() trả
      // sai kiểu Future<Set<String>> và test gãy.
      newShopItemsProvider.overrideWith((ref) async => const <String>{}),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const MaterialApp(home: HomeScreen()),
      ),
    );
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(find.byType(HomeScreen), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Đang xem thử chủ đề + bạn đồng hành.
    final container =
        ProviderScope.containerOf(tester.element(find.byType(HomeScreen)));
    container.read(trialThemeIdProvider.notifier).state = 'theme_x';
    container.read(trialCompanionIdProvider.notifier).state = 'comp_x';
    await tester.pump();
    expect(container.read(trialThemeIdProvider), 'theme_x');
    expect(container.read(trialCompanionIdProvider), 'comp_x');

    // Rời màn hình chính → dispose chạy. Giữ nguyên ProviderScope
    // (chỉ thay HomeScreen) để container còn sống mà kiểm tra.
    await tester.pumpWidget(
      ProviderScope(
        overrides: overrides,
        child: const MaterialApp(home: SizedBox()),
      ),
    );
    // Việc xóa xem thử được hẹn sang frame kế tiếp (postFrameCallback
    // trong dispose) — pump thêm để callback chạy.
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(container.read(trialThemeIdProvider), isNull,
        reason: 'dispose phải thoát xem thử chủ đề');
    expect(container.read(trialCompanionIdProvider), isNull,
        reason: 'dispose phải thoát xem thử bạn đồng hành');
    expect(fakeSound.calls.any((c) => c.contains('stopWaves')), isTrue,
        reason: 'dispose phải dừng tiếng sóng');
    expect(fakeSound.calls.any((c) => c.contains('stopMusic')), isTrue,
        reason: 'dispose phải dừng nhạc nền');
  });
}
