import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/data_loader.dart';
import '../data/island_catalog.dart';
import '../game/mascot/mascot_controller.dart';
import '../game/mascot/outfits.dart';
import '../game/island/island_build_logic.dart';
import '../game/map/companion_logic.dart';
import '../game/minigame/event_logic.dart';
import '../game/minigame/noel_logic.dart';
import '../game/map/map_theme_logic.dart';
import '../game/shop/shop_items.dart';
import '../models/question.dart';

import '../services/asset_pack_service.dart';
import '../services/avatar_logic.dart';
import '../services/badge_service.dart';
import '../services/data_update_service.dart';
import '../services/event_sync_service.dart';
import '../services/stats_event_logic.dart';
import '../services/database_service.dart';
import '../services/haptic_service.dart';
import '../services/profile_logic.dart';
import '../services/quest_logic.dart';
import '../services/quest_service.dart';
import '../services/review_logic.dart';
import '../services/shop_new_logic.dart';
import '../services/sound_service.dart';

/// Riverpod state — đã chốt dùng Riverpod (không dùng Provider).

/// Database singleton.
final databaseProvider = Provider<AppDatabase>((ref) => AppDatabase.instance);

/// Dịch vụ gói asset (splash dùng qua provider để test thay được).
final assetPackServiceProvider = Provider<AssetPackService>(
    (ref) => AssetPackService(ref.watch(databaseProvider)));

// --- Hồ sơ bé (Đợt 4) ---

/// Mọi hồ sơ bé, theo thứ tự tạo.
final profilesProvider = FutureProvider<List<ChildProfile>>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.watch(databaseProvider).profiles();
});

/// Id hồ sơ đang chọn. Splash nạp từ settings lúc mở app; đổi hồ
/// sơ qua [switchProfile] để đồng bộ DB + nạp lại mọi số liệu.
final activeProfileIdProvider = StateProvider<int>((ref) => 1);

/// Hồ sơ đang chọn (null khi chưa có hồ sơ nào — cần tạo lần đầu).
final activeProfileProvider = FutureProvider<ChildProfile?>((ref) async {
  final id = ref.watch(activeProfileIdProvider);
  final all = await ref.watch(profilesProvider.future);
  for (final p in all) {
    if (p.id == id) return p;
  }
  return all.isEmpty ? null : all.first;
});

/// Đổi sang hồ sơ [id]: cập nhật DB (activeProfileId + settings),
/// chốt nhiệm vụ/chuỗi của bé đó, rồi nạp lại toàn bộ số liệu.
/// Đợt 4 bước 2: đổi sang hồ sơ lớp khác thì kiểm tra/tải luôn dữ
/// liệu của lớp đó ở nền (không tải trùng đảo đã đúng version).
Future<void> switchProfile(WidgetRef ref, int id) async {
  final db = ref.read(databaseProvider);
  db.activeProfileId = id;
  await db.saveActiveProfileId(id);
  ref.read(activeProfileIdProvider.notifier).state = id;
  // Chốt ngày cho bé mới chọn (nhiệm vụ + chuỗi của bé đó) và giữ
  // kết quả để Home chào đúng bé vừa chọn lúc mở app.
  ref.read(dayStartInfoProvider.notifier).state =
      await ref.read(questServiceProvider).ensureToday();
  ref.read(progressRefreshProvider.notifier).state++;
  final profile = await db.profileById(id);
  // Log thống kê: bé vừa chọn hồ sơ + đẩy hàng đợi sự kiện tồn.
  if (profile != null) {
    logEventsAndSync(db, [
      buildProfileSelectEvent(
        profile:
            EventProfile(id: profile.id, name: profile.name, grade: profile.grade),
      ),
    ]);
  }
  checkAndUpdateData(null, db, profile?.grade ?? 5, profile?.name ?? '')
      .then((result) {
    if (result.newBottleMessages > 0) {
      ref.read(progressRefreshProvider.notifier).state++;
    }
    if (!result.hasUpdates) return;
    ref.invalidate(islandsProvider);
    ref.read(dataUpdateNoticeProvider.notifier).state =
        'Có bài học mới vừa được cập nhật!';
  }).catchError((_) {});
}

/// Kiểm tra + tải bài học cho lớp của hồ sơ đang chọn (Đợt 4 bước 2).
/// Dùng ở nút «Thử tải lại» của màn chờ tải; có bản mới thì nạp lại
/// danh sách đảo. Trả về kết quả để màn hình báo cho bé/phụ huynh.
Future<DataUpdateResult> syncDataForActiveProfile(WidgetRef ref) async {
  final profile = await ref.read(activeProfileProvider.future);
  final result = await checkAndUpdateData(null, ref.read(databaseProvider),
      profile?.grade ?? 5, profile?.name ?? '');
  if (result.newBottleMessages > 0) {
    ref.read(progressRefreshProvider.notifier).state++;
  }
  if (result.hasUpdates) {
    ref.invalidate(islandsProvider);
  }
  return result;
}

/// Dịch vụ âm thanh (1 instance cho cả app).
final soundServiceProvider = Provider<SoundService>((ref) {
  final service = SoundService();
  ref.onDispose(service.dispose);
  return service;
});

/// Theme giao diện event đang áp dụng (phase event): đọc season_json
/// đã tải từ Soạn bài, event đóng/thiếu cấu hình → theme rỗng.
final eventThemeProvider = FutureProvider<EventTheme>((ref) async {
  final db = ref.read(databaseProvider);
  final raw = await db.seasonJson();
  if (raw == null) return const EventTheme();
  try {
    final config = parseEventConfig(jsonDecode(raw));
    return activeEventTheme(config, todayString(DateTime.now()));
  } catch (_) {
    return const EventTheme();
  }
});

/// Season đang mở (để banner shop Noel lấy ngày kết thúc):
/// đọc season_json, event đóng/thiếu cấu hình → null.
final eventSeasonProvider = FutureProvider<SeasonConfig?>((ref) async {
  final db = ref.read(databaseProvider);
  final raw = await db.seasonJson();
  if (raw == null) return null;
  try {
    final config = parseEventConfig(jsonDecode(raw));
    if (config == null) return null;
    return eventIsOpen(config, todayString(DateTime.now()))
        ? config.season
        : null;
  } catch (_) {
    return null;
  }
});

/// Bật/tắt âm thanh (đồng bộ với bảng settings).
final soundOnProvider = StateProvider<bool>((ref) => true);

/// Bật/tắt nhạc nền (đồng bộ với bảng settings).
final musicOnProvider = StateProvider<bool>((ref) => true);

/// Bật/tắt rung (đồng bộ với bảng settings).
final hapticsOnProvider = StateProvider<bool>((ref) => true);

/// Dịch vụ rung (1 instance cho cả app).
final hapticServiceProvider = Provider<HapticService>((ref) {
  final service = HapticService();
  ref.listen(hapticsOnProvider, (_, v) => service.enabled = v);
  ref.listen(reduceEffectsProvider, (_, v) => service.reduceEffects = v);
  return service;
});

/// Giảm hiệu ứng cho máy yếu (đồng bộ với bảng settings).
final reduceEffectsProvider = StateProvider<bool>((ref) => false);

/// Cho phép bỏ qua câu hỏi — phụ huynh xem trước câu hỏi (DB v13).
final allowSkipProvider = StateProvider<bool>((ref) => false);

/// F6: phụ huynh bật tính giờ cho mini game (mặc định tắt).
final minigameTimerProvider = StateProvider<bool>((ref) => false);

/// Thời gian chờ đóng popup Tip do phụ huynh cấu hình:
/// -1 = tự động, 0 = không chờ, >0 = cố định số giây.
/// Splash nạp từ settings; Góc phụ huynh đổi thì cập nhật cả DB.
final tipReadSecondsProvider = StateProvider<int>((ref) => -1);

/// Dịch vụ nhiệm vụ ngày + chuỗi ngày (F2).
final questServiceProvider =
    Provider<QuestService>((ref) => QuestService(ref.read(databaseProvider)));

/// Kết quả chốt ngày lúc mở app (chuỗi đứt / khiên đã dùng) — màn
/// hình chính đọc một lần để linh vật nói đúng câu rồi xóa.
final dayStartInfoProvider = StateProvider<DayStartInfo?>((ref) => null);

/// 3 nhiệm vụ hôm nay (F2).
final todayQuestsProvider = FutureProvider<List<QuestView>>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.read(questServiceProvider).todayQuests();
});

/// Trạng thái chuỗi ngày (F2).
final streakProvider = FutureProvider<StreakState>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.read(questServiceProvider).streakState();
});

/// Mọi thư của ba, mới nhất trước (F3).
final bottleMessagesProvider =
    FutureProvider<List<Map<String, Object?>>>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.read(databaseProvider).bottleMessages();
});

/// Số thư chưa mở (F3) — cho chai trên bản đồ + chấm đỏ.
final unopenedBottleProvider = FutureProvider<int>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.read(databaseProvider).unopenedBottleCount();
});

/// Dịch vụ huy hiệu (F4).
final badgeServiceProvider = Provider<BadgeService>((ref) {
  return BadgeService(ref.read(databaseProvider));
});

/// Huy hiệu mới cấp, chờ hiện sau màn kết quả (F4).
final pendingBadgesProvider = StateProvider<List<BadgeAward>>((ref) => []);

/// Số huy hiệu chưa xem (F4) — chấm đỏ menu «Thêm».
final unseenBadgeProvider = FutureProvider<int>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.read(databaseProvider).unseenBadgeCount();
});

/// Kiểm tra + cấp huy hiệu sau một lượt học; huy hiệu mới xếp hàng
/// chờ hiện ở màn kết quả.
Future<void> checkBadges(WidgetRef ref) async {
  final awards = await ref.read(badgeServiceProvider).checkAndAward();
  if (awards.isNotEmpty) {
    ref.read(pendingBadgesProvider.notifier).state = [
      ...ref.read(pendingBadgesProvider),
      ...awards,
    ];
  }
}

/// Thuyền cần chạy sang đảo mới khi về bản đồ (sau lần đầu mở đảo).
/// Giá trị là id đảo đích; bản đồ chạy xong thì xóa về null.
final pendingSailProvider = StateProvider<String?>((ref) => null);

/// Dữ liệu các đảo thuộc lớp của hồ sơ đang chọn (Đợt 4 bước 2):
/// đọc từ kho nội dung SQLite (đồng bộ từ app Soạn bài trên máy 92);
/// lần mở đầu kho trống thì nạp bản dự phòng đảo 1 đóng gói trong
/// assets (chỉ hồ sơ lớp 5). Đảo chưa có nội dung thì vắng mặt
/// ("Sắp có"); hồ sơ lớp chưa có đảo nào → map rỗng (màn chờ tải).
final islandsProvider = FutureProvider<Map<String, IslandData>>((ref) async {
  final profile = await ref.watch(activeProfileProvider.future);
  final grade = profile?.grade ?? 5;
  final result =
      await DataLoader().loadAll(islandOrderIdsForGrade(grade), grade: grade);
  if (result.errors.isNotEmpty) {
    // Debug mode: báo rõ lỗi dữ liệu thay vì im lặng.
    throw StateError('Lỗi dữ liệu:\n${result.errors.join('\n')}');
  }
  return result.islands;
});

/// Thông báo "có bài học mới" sau khi cập nhật dữ liệu qua mạng.
/// Màn hình chính đọc rồi xóa về null.
final dataUpdateNoticeProvider = StateProvider<String?>((ref) => null);

/// Đếm số lần cần nạp lại tiến độ (tăng sau mỗi lượt chơi xong).
final progressRefreshProvider = StateProvider<int>((ref) => 0);

/// Tiến độ các đảo (sao + mở khóa).
final islandProgressProvider =
    FutureProvider<Map<String, IslandProgress>>((ref) async {
  ref.watch(progressRefreshProvider);
  final db = ref.watch(databaseProvider);
  return db.allIslandProgress();
});

/// Các bài học đã hoàn thành của 1 đảo.
final doneLessonsProvider =
    FutureProvider.family<Set<String>, String>((ref, islandId) async {
  ref.watch(progressRefreshProvider);
  final db = ref.watch(databaseProvider);
  return db.doneLessonIds(islandId);
});

/// Các bài học đã xem (mở màn Học) của 1 đảo.
final viewedLessonsProvider =
    FutureProvider.family<Set<String>, String>((ref, islandId) async {
  ref.watch(progressRefreshProvider);
  final db = ref.watch(databaseProvider);
  return db.viewedLessonIds(islandId);
});

/// Cảm xúc linh vật hiện tại.
enum MascotMood { neutral, happy, sad, excited, think }

final mascotMoodProvider =
    StateProvider<MascotMood>((ref) => MascotMood.neutral);

/// Sự kiện phản ứng linh vật (F9 mục 3.3): các màn phát sự kiện,
/// `OutfitMascot` đang hiển thị lắng nghe và chạy trạng thái.
final mascotReactionProvider = StateProvider<MascotReaction?>((ref) => null);

/// Phát một phản ứng linh vật (tự tăng số thứ tự).
void fireMascotReaction(WidgetRef ref, MascotState state,
    {Outfit? outfit, String? bubbleText}) {
  final prev = ref.read(mascotReactionProvider);
  ref.read(mascotReactionProvider.notifier).state = MascotReaction(
    state,
    outfit: outfit,
    bubbleText: bubbleText,
    seq: (prev?.seq ?? 0) + 1,
  );
}

/// Danh mục cửa hàng (assets/config/shop_items.json).
final shopItemsProvider = FutureProvider<List<ShopItem>>((ref) async {
  return loadShopItems();
});

/// Toàn bộ id vật phẩm trong cửa hàng (món lẻ + trang phục + chủ
/// đề bản đồ + bạn đồng hành + ảnh đại diện) — để tính món «mới».
final shopCatalogIdsProvider = FutureProvider<Set<String>>((ref) async {
  final items = await ref.watch(shopItemsProvider.future);
  final outfits = await loadOutfits();
  final themes = await ref.watch(mapThemesProvider.future);
  final companions = await ref.watch(companionDefsProvider.future);
  final avatars = await ref.watch(avatarDefsProvider.future);
  return {
    for (final i in items) i.id,
    for (final o in outfits) o.ownedId,
    for (final t in themes) t.id,
    for (final c in companions) c.id,
    for (final a in avatars) a.ownedId,
  };
});

/// Vật phẩm cửa hàng bé chưa xem (đợt cập nhật mới thêm) — hiện
/// chấm đỏ ở ô Cửa hàng trên dock + dấu «Mới» trên thẻ món.
final newShopItemsProvider = FutureProvider<Set<String>>((ref) async {
  ref.watch(progressRefreshProvider);
  final catalog = await ref.watch(shopCatalogIdsProvider.future);
  final db = ref.watch(databaseProvider);
  final seen = await db.seenShopItemIds();
  return newShopItemIds(catalog, seen);
});

/// Số xu hiện có của bé.
final coinsProvider = FutureProvider<int>((ref) async {
  ref.watch(progressRefreshProvider);
  final db = ref.watch(databaseProvider);
  return db.coins();
});

/// Số câu trong Hộp ôn đã đến hạn hôm nay (Đợt A).
final dueReviewCountProvider = FutureProvider<int>((ref) async {
  ref.watch(progressRefreshProvider);
  final db = ref.watch(databaseProvider);
  return db.dueReviewCount();
});

/// Thống kê kỹ năng (tag chính của câu) — cho gợi ý kỹ năng yếu.
final skillStatsProvider = FutureProvider<List<SkillStat>>((ref) async {
  ref.watch(progressRefreshProvider);
  final db = ref.watch(databaseProvider);
  return db.skillStats();
});

/// Hoạt động 7 ngày qua cho bảng phụ huynh (Đợt B).
final recentActivityProvider =
    FutureProvider<({int total, int correct})>((ref) async {
  ref.watch(progressRefreshProvider);
  final db = ref.watch(databaseProvider);
  return db.recentActivity();
});

/// Các món đã mua.
final ownedItemsProvider = FutureProvider<Set<String>>((ref) async {
  ref.watch(progressRefreshProvider);
  final db = ref.watch(databaseProvider);
  return db.ownedItemIds();
});

/// Các món đang mặc/dùng.
final equippedItemsProvider = FutureProvider<Set<String>>((ref) async {
  ref.watch(progressRefreshProvider);
  final db = ref.watch(databaseProvider);
  return db.equippedItemIds();
});

/// Món bé đang mơ (F7 mục 7C.2) — id trong owned_items.
final wishItemProvider = FutureProvider<String?>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.watch(databaseProvider).wishItemId();
});

/// Trạng thái ống heo (F7 mục 7C.2).
final piggyProvider =
    FutureProvider<({int balance, String? lastInterestWeek})>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.watch(databaseProvider).piggyState();
});

/// Định nghĩa công trình đảo của tớ (assets/config/island_build.json).
final islandBuildDefsProvider =
    FutureProvider<List<IslandBuilding>>((ref) async {
  return loadIslandBuild();
});

/// Cấp công trình đảo của tớ (F7 mục 7C.3).
final islandBuildLevelsProvider = FutureProvider<Map<String, int>>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.watch(databaseProvider).islandBuildLevels();
});

/// Định nghĩa chủ đề bản đồ (assets/config/map_themes.json).
final mapThemesProvider = FutureProvider<List<MapTheme>>((ref) async {
  return loadMapThemes();
});

/// Id chủ đề bản đồ đang dùng (F7 mục 7C.4), null = ban ngày.
final mapThemeIdProvider = FutureProvider<String?>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.watch(databaseProvider).mapThemeId();
});

/// Định nghĩa bạn đồng hành (assets/config/companions.json).
final companionDefsProvider = FutureProvider<List<Companion>>((ref) async {
  return loadCompanions();
});

/// Cấp từng bạn đồng hành (F7 mục 7C.5).
final companionLevelsProvider = FutureProvider<Map<String, int>>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.watch(databaseProvider).companionLevels();
});

/// Bạn đồng hành đang đi theo thuyền (F7 mục 7C.5).
final activeCompanionIdProvider = FutureProvider<String?>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.watch(databaseProvider).activeCompanionId();
});

/// Định nghĩa ảnh đại diện (assets/config/avatars.json).
final avatarDefsProvider = FutureProvider<List<AvatarDef>>((ref) async {
  return loadAvatars();
});

/// Avatar đã chọn của hồ sơ đang chọn (null = mặc định theo
/// giới tính — resolve bằng resolveAvatarId ở nơi hiển thị).
final profileAvatarIdProvider = FutureProvider<String?>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.watch(databaseProvider).avatarId();
});

/// Avatar đã chọn của mọi hồ sơ — cho bảng «Đổi bé».
final profileAvatarIdsProvider = FutureProvider<Map<int, String?>>((ref) async {
  ref.watch(progressRefreshProvider);
  return ref.watch(databaseProvider).profileAvatarIds();
});

/// Xem thử tạm trên bản đồ: id chủ đề đang xem thử (chưa mua).
/// Chỉ ở bộ nhớ, không ghi DB — thoát xem thử hoặc rời màn hình
/// chính là về chủ đề thật.
final trialThemeIdProvider = StateProvider<String?>((ref) => null);

/// Xem thử tạm trên bản đồ: id bạn đồng hành đang xem thử
/// (chưa mua, hiện ở cấp 1). Chỉ ở bộ nhớ, không ghi DB.
final trialCompanionIdProvider = StateProvider<String?>((ref) => null);
