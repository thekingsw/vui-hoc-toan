import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/island_catalog.dart';
import '../game/game_image.dart';
import '../game/map/boat_scene.dart';
import '../game/map/companion_logic.dart';
import '../game/map/companion_sprite.dart';
import '../game/map/map_theme_logic.dart';
import '../game/map/map_theme_painter.dart';
import '../game/mascot/outfit_mascot.dart';
import '../game/shop/loadout.dart';
import '../game/shop/shop_items.dart';
import '../game/map/island_sprite.dart';
import '../game/map/island_state.dart';
import '../game/map/map_layout.dart';
import '../game/shop/shop_screen.dart';
import '../models/question.dart';
import 'playground_screen.dart';
import '../providers/app_providers.dart';
import '../services/app_icon_service.dart';
import '../services/avatar_logic.dart';
import '../services/database_service.dart';
import '../services/profile_logic.dart';
import '../services/quest_logic.dart';
import '../services/quest_service.dart';
import '../services/review_logic.dart';
import '../services/skill_logic.dart';
import '../services/scoring.dart';
import '../theme/game_theme.dart';
import '../widgets/bottle_widget.dart';
import '../widgets/data_update_banner.dart';
import '../widgets/grade_waiting_view.dart';
import '../widgets/home_dock.dart';
import '../widgets/home_hud.dart';
import '../widgets/map_trial_bar.dart';
import '../widgets/more_menu.dart';
import '../widgets/profile_switch_sheet.dart';
import '../widgets/quest_sheet.dart';
import '../widgets/reindeer_flyby.dart';
import '../widgets/snowfall.dart';
import '../widgets/speech_bubble.dart';
import '../widgets/tip_dialog.dart';
import '../widgets/star_row.dart';
import '../widgets/streak_milestone_dialog.dart';
import '../widgets/streak_progress_sheet.dart';
import 'island_screen.dart';
import 'mailbox_screen.dart';
import 'review_screen.dart';
import 'su_dia_screen.dart';
import 'treasure_island_screen.dart';

/// Home: bản đồ biển cuộn dọc (SPEC giao diện mục 3).
/// Đảo 1 ở dưới cùng, hành trình đi từ dưới lên; thuyền đậu cạnh đảo
/// hiện tại và chạy sang đảo mới khi vừa mở khóa.
class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen>
    with TickerProviderStateMixin {
  MapLayoutData? _layout;
  final _scroll = ScrollController();
  late final AnimationController _bounce;
  late final AnimationController _sail;
  bool _scrolledToCurrent = false;
  String? _speech;
  Timer? _speechTimer;
  String? _sailingTo;
  String? _shakeIslandId;
  int _shakeCount = 0;
  bool _checkingData = false;

  /// Container của ProviderScope, lưu lúc còn mounted để dispose
  /// vẫn đọc được provider (ref không dùng được sau dispose).
  ProviderContainer? _container;

  @override
  void initState() {
    super.initState();
    _bounce = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _sail = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    loadMapLayout().then((layout) {
      if (mounted) setState(() => _layout = layout);
    });
    // Sóng biển + nhạc nền ở bản đồ (F1). Event đang mở + có nhạc
    // event thì phát nhạc event thay nhạc thường (phase event).
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final sound = ref.read(soundServiceProvider);
      sound.startWaves();
      final theme = await ref.read(eventThemeProvider.future);
      if (!mounted) return;
      sound.setEventMusic(theme.music);
      sound.startMusic();
      // Icon app theo event (1.27.13): áp dụng một lần lúc mở app.
      AppIconService.applyEventIcon(theme);
      _questGreeting();
      // Tip of the day: hiện 1 lần mỗi lần mở app (sau splash,
      // trước khi bé chơi). Không có tip thì bỏ qua im lặng.
      final profile = await ref.read(activeProfileProvider.future);
      if (mounted && profile != null) {
        final islands = await ref.read(islandsProvider.future);
        if (!mounted) return;
        await maybeShowDailyTips(
          context: context,
          db: ref.read(databaseProvider),
          grade: profile.grade,
          islands: islands,
        );
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _container ??= ProviderScope.containerOf(context);
  }

  /// Linh vật chào theo tình hình chuỗi/nhiệm vụ (DESIGN F2.4) —
  /// chỉ nói một lần lúc mở app.
  Future<void> _questGreeting() async {
    final info = ref.read(dayStartInfoProvider);
    ref.read(dayStartInfoProvider.notifier).state = null;
    if (info != null && info.streakBroken) {
      _say('Mình bắt đầu hành trình mới nhé!');
      return;
    }
    if (info != null && info.streakDropped) {
      _say('Chuỗi ngày lùi về mốc trước rồi, mình học tiếp để lên lại nhé!');
      return;
    }
    final quests = await ref.read(questServiceProvider).todayQuests();
    final left = quests.where((q) => !q.claimed).length;
    if (left > 0 && mounted) {
      _say('Hôm nay còn $left nhiệm vụ');
    }
  }

  void _openQuests() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const QuestSheet(),
    );
  }

  /// Chạm chip ngọn lửa: mở bảng tiến trình chuỗi + rương mốc.
  void _openStreakProgress() {
    ref.read(soundServiceProvider).playTap();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const StreakProgressSheet(),
    );
  }

  /// Chạm chai thư (F3): có thư chưa mở thì mở thư cũ nhất chưa mở,
  /// không thì vào Hộp thư đọc lại.
  Future<void> _onBottleTap(BuildContext ctx) async {
    ref.read(soundServiceProvider).playTap();
    // Mở thư là rời bản đồ — hết xem thử.
    _exitTrial();
    final rows = await ref.read(databaseProvider).bottleMessages();
    if (!ctx.mounted) return;
    final unopened = rows.where((r) => r['opened_at'] == null).toList();
    if (unopened.isNotEmpty) {
      await openLetter(ctx, ref, unopened.last);
    } else {
      await Navigator.of(ctx).push(
        MaterialPageRoute(builder: (_) => const MailboxScreen()),
      );
    }
  }

  void _openMore() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const MoreMenuSheet(),
    );
  }

  /// Chạm avatar trên HUD: mở bảng «Đổi bé» (Đợt 4 — avatar hồ sơ).
  void _openProfileSwitch() {
    ref.read(soundServiceProvider).playTap();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => const ProfileSwitchSheet(),
    );
  }

  /// Ảnh avatar + màu viền của hồ sơ đang chọn cho HUD (null khi
  /// chưa nạp xong danh mục avatar — HUD tự ẩn viên thuốc avatar).
  ({String? asset, Color color, String? name}) _hudAvatar() {
    final profile = ref.watch(activeProfileProvider).valueOrNull;
    final defs = ref.watch(avatarDefsProvider).valueOrNull ?? const [];
    final chosenId = ref.watch(profileAvatarIdProvider).valueOrNull;
    final ownedIds =
        ref.watch(ownedItemsProvider).valueOrNull ?? const <String>{};
    final avatarId = resolveAvatarId(
      defs,
      gender: profile?.gender ?? genderBoy,
      chosenId: chosenId,
      ownedIds: ownedIds,
    );
    return (
      asset: avatarById(defs, avatarId)?.asset,
      color: profileColor(profile?.id ?? 1),
      name: profile?.name,
    );
  }

  void _onDockSelect(DockSlot slot) {
    ref.read(soundServiceProvider).playTap();
    // Rời bản đồ thì hết xem thử (về món đang dùng thật).
    if (slot != DockSlot.map) _exitTrial();
    switch (slot) {
      case DockSlot.map:
        break; // Đang ở bản đồ.
      case DockSlot.quests:
        _openQuests();
      case DockSlot.shop:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const ShopScreen()),
        );
      case DockSlot.more:
        _openMore();
      case DockSlot.play:
        Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => const PlaygroundScreen()),
        );
    }
  }

  /// Thoát xem thử: xóa trạng thái tạm, về chủ đề/bạn đang dùng
  /// thật (không đụng DB). Dùng container đã lưu thay cho ref để
  /// gọi được cả trong dispose.
  void _exitTrial() {
    final container = _container;
    if (container == null) return;
    container.read(trialThemeIdProvider.notifier).state = null;
    container.read(trialCompanionIdProvider.notifier).state = null;
  }

  void _checkMilestone() {
    final m = ref.read(questServiceProvider).consumeMilestone();
    if (m == null || !mounted) return;
    showDialog<void>(
      context: context,
      builder: (_) => StreakMilestoneDialog(days: m),
    );
  }

  @override
  void dispose() {
    // Rời màn hình chính là hết xem thử. Dùng container đã lưu
    // (không dùng ref — ref không còn hợp lệ trong dispose).
    // Riverpod cấm sửa provider ngay trong dispose nên việc xóa
    // trạng thái xem thử hẹn sang frame kế tiếp; dừng nhạc/sóng
    // là gọi method trên service (không sửa provider) nên làm ngay.
    final container = _container;
    if (container != null) {
      container.read(soundServiceProvider).stopWaves();
      container.read(soundServiceProvider).stopMusic();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          container.read(trialThemeIdProvider.notifier).state = null;
          container.read(trialCompanionIdProvider.notifier).state = null;
        } on StateError {
          // Container đã bị dispose cùng lúc (app đang tắt) — bỏ qua.
        }
      });
    }
    _bounce.dispose();
    _sail.dispose();
    _scroll.dispose();
    _speechTimer?.cancel();
    super.dispose();
  }

  void _say(String text) {
    setState(() => _speech = text);
    _speechTimer?.cancel();
    _speechTimer = Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _speech = null);
    });
  }

  void _startSail(String targetId) {
    if (_sailingTo != null) return;
    setState(() => _sailingTo = targetId);
    _sail.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      ref.read(pendingSailProvider.notifier).state = null;
      setState(() => _sailingTo = null);
    });
  }

  @override
  Widget build(BuildContext context) {
    final islandsAsync = ref.watch(islandsProvider);
    final progressAsync = ref.watch(islandProgressProvider);
    final reduceEffects = ref.watch(reduceEffectsProvider);
    // Thông báo cập nhật dữ liệu hiện bằng banner nổi
    // (DataUpdateNoticeBanner) tới khi bấm đóng, không dùng
    // SnackBar tự tắt nữa.
    ref.listen<String?>(pendingSailProvider, (prev, next) {
      if (next != null && _layout != null) _startSail(next);
    });
    // Mốc chuỗi vừa chạm sau một lượt chơi (F2.5).
    ref.listen<int>(progressRefreshProvider, (prev, next) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _checkMilestone());
    });
    // Icon app theo event (1.27.13): theme đổi (mở/hết event) thì
    // đổi icon launcher cho khớp (lúc mở app áp dụng ở initState).
    ref.listen(eventThemeProvider, (_, theme) {
      final t = theme.valueOrNull;
      if (t != null) AppIconService.applyEventIcon(t);
    });

    return Scaffold(
      body: islandsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text('Lỗi dữ liệu:\n$e',
                style: const TextStyle(color: Colors.red)),
          ),
        ),
        data: (islands) {
          // Đợt 4 bước 2: hồ sơ lớp chưa có đảo nào của lớp mình
          // đã tải về → màn chờ tải, không hiện nhầm đảo lớp khác.
          if (islands.isEmpty) {
            return _buildWaiting(context, reduceEffects);
          }
          return progressAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Center(child: Text('Lỗi tiến độ: $e')),
            data: (progress) {
              if (_layout == null) {
                return const Center(child: CircularProgressIndicator());
              }
              return _buildMap(context, islands, progress, reduceEffects);
            },
          );
        },
      ),
    );
  }

  /// Nút «Thử tải lại» ở màn chờ tải: kiểm tra dữ liệu của lớp hồ
  /// sơ đang chọn; có đảo mới thì bản đồ tự hiện lại.
  Future<void> _onRetryData() async {
    if (_checkingData) return;
    setState(() => _checkingData = true);
    final messenger = ScaffoldMessenger.of(context);
    final profile = await ref.read(activeProfileProvider.future);
    final grade = profile?.grade ?? 5;
    final result = await syncDataForActiveProfile(ref);
    if (!mounted) return;
    setState(() => _checkingData = false);
    if (result.hasUpdates) {
      messenger.showSnackBar(
        const SnackBar(content: Text('Có bài học mới vừa được cập nhật!')),
      );
    } else if (result.errors.isNotEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(result.errors.first)),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(content: Text('Chưa có bài học mới cho lớp $grade.')),
      );
    }
  }

  /// Màn chờ tải (Đợt 4 bước 2): nền biển + thẻ chờ + HUD/dock như
  /// bản đồ để phụ huynh vẫn đổi bé được qua menu «Thêm».
  Widget _buildWaiting(BuildContext context, bool reduceEffects) {
    final grade = ref.watch(activeProfileProvider).valueOrNull?.grade ?? 5;
    final media = MediaQuery.of(context);
    final hudHeight = media.padding.top + HomeHud.barHeight;
    final dockHeight = HomeDock.barHeight + media.padding.bottom;
    final coins = ref.watch(coinsProvider).maybeWhen(
          data: (c) => c,
          orElse: () => 0,
        );
    final streak = ref.watch(streakProvider).valueOrNull;
    final quests = ref.watch(todayQuestsProvider).valueOrNull ?? const [];
    final hasClaimable = quests.any((q) => q.claimable);
    final unfinishedQuests = unfinishedQuestCount(quests);
    final hasUnopenedBottle =
        (ref.watch(unopenedBottleProvider).value ?? 0) > 0;
    final hasUnseenBadge = (ref.watch(unseenBadgeProvider).value ?? 0) > 0;
    final hasNewShopItems =
        (ref.watch(newShopItemsProvider).value ?? const <String>{}).isNotEmpty;
    final hudAvatar = _hudAvatar();

    return Stack(
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: seaGradientFor(defaultMapThemeId),
              ),
            ),
          ),
        ),
        GradeWaitingView(
          grade: grade,
          checking: _checkingData,
          onRetry: _onRetryData,
        ),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: HomeHud(
            stars: 0,
            coins: coins,
            streakDays: streak?.current ?? 0,
            streakActiveToday:
                streak?.lastActive == todayString(DateTime.now()),
            streakDot: hasClaimable,
            menuDot: false,
            onStreakTap: _openStreakProgress,
            onCoinsTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ShopScreen()),
              );
            },
            onMenuTap: _openMore,
            avatarAsset: hudAvatar.asset,
            profileName: hudAvatar.name,
            profileColor: hudAvatar.color,
            onAvatarTap: _openProfileSwitch,
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          top: hudHeight + 8,
          child: const DataUpdateNoticeBanner(),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: HomeDock(
            dots: {
              DockSlot.quests: hasClaimable,
              DockSlot.shop: hasNewShopItems,
              DockSlot.more: hasUnopenedBottle || hasUnseenBadge,
            },
            badges: {DockSlot.quests: unfinishedQuests},
            visibleSlots: const [
              DockSlot.map,
              DockSlot.quests,
              DockSlot.shop,
              DockSlot.play,
              DockSlot.more,
            ],
            onSelect: _onDockSelect,
          ),
        ),
        Positioned(
          right: 24,
          bottom: dockHeight + 16,
          child: BottleWidget(
            hasUnopened: hasUnopenedBottle,
            onTap: () => _onBottleTap(context),
          ),
        ),
      ],
    );
  }

  Widget _buildMap(
    BuildContext context,
    Map<String, IslandData> islands,
    Map<String, IslandProgress> progress,
    bool reduceEffects,
  ) {
    final layout = _layout!;
    // Catalog theo lớp của hồ sơ đang chọn (Đợt 4): bản đồ chỉ hiện
    // đảo của lớp đó, mở khóa theo thứ tự trong lớp.
    final grade = ref.watch(activeProfileProvider).valueOrNull?.grade ?? 5;
    final catalog = catalogForGrade(grade);
    final order = islandOrderIdsForGrade(grade);
    final bestStars = <String, int>{
      for (final id in order) id: progress[id]?.bestStars ?? 0,
    };
    final parentUnlocked = <String>{
      for (final id in order)
        if (progress[id]?.unlockedByParent ?? false) id,
    };
    final states = <String, IslandDisplayState>{
      for (var i = 0; i < order.length; i++)
        order[i]: islandDisplayState(
          hasData: islands.containsKey(order[i]),
          unlocked: isIslandUnlocked(i, bestStars, parentUnlocked, order),
          bestStars: bestStars[order[i]] ?? 0,
        ),
    };
    final currentId = currentIslandId(order, states);
    final totalStars = bestStars.values.fold(0, (a, b) => a + b);

    // F7 mục 7C.4–7C.5: chủ đề bản đồ + bạn đồng hành đang đi theo.
    // Xem thử tạm (provider bộ nhớ): chủ đề/bạn đang xem thử được
    // ưu tiên áp lên bản đồ, không ghi DB.
    final trialThemeId = ref.watch(trialThemeIdProvider);
    final trialCompanionId = ref.watch(trialCompanionIdProvider);
    final mapTheme = resolveMapTheme(
      ref.watch(mapThemesProvider).valueOrNull ?? const [],
      trialThemeId ?? ref.watch(mapThemeIdProvider).valueOrNull,
    );
    final companionLevels =
        ref.watch(companionLevelsProvider).valueOrNull ?? const {};
    final activeCompanionId = ref.watch(activeCompanionIdProvider).valueOrNull;
    final companionDefs =
        ref.watch(companionDefsProvider).valueOrNull ?? const <Companion>[];
    Companion? activeCompanion;
    var activeCompanionLevel = 1;
    if (trialCompanionId != null) {
      // Bạn đang xem thử đi theo thuyền ở cấp 1 (không nhảy/hát).
      for (final c in companionDefs) {
        if (c.id == trialCompanionId) activeCompanion = c;
      }
      activeCompanionLevel = 1;
    } else {
      for (final c in companionDefs) {
        if (c.id == activeCompanionId && (companionLevels[c.id] ?? 0) > 0) {
          activeCompanion = c;
          activeCompanionLevel = companionLevels[c.id] ?? 1;
        }
      }
    }
    // Nhãn thanh xem thử (null = không xem thử).
    String? trialLabel;
    if (trialThemeId != null || trialCompanionId != null) {
      final parts = <String>[
        if (trialThemeId != null) mapTheme.name,
        if (trialCompanionId != null && activeCompanion != null)
          activeCompanion.name,
      ];
      trialLabel = parts.isEmpty ? 'món mới' : parts.join(' + ');
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final perIsland = layout.canvasHeightPerIsland;
        // Chiều cao bản đồ tính theo đảo của lớp đang hiện (layout
        // chứa vị trí của mọi lớp).
        final orderSet = order.toSet();
        final maxY = layout.islands
            .where((s) => orderSet.contains(s.id))
            .map((s) => s.y)
            .reduce(max);
        final totalHeight = perIsland * (maxY + 1) + 160;

        Offset centerOf(MapIslandSpot spot) {
          final yFromBottom = spot.y * perIsland + perIsland * 0.55 + 60;
          return Offset(spot.x * width, totalHeight - yFromBottom);
        }

        final centers = <String, Offset>{
          for (final spot in layout.islands) spot.id: centerOf(spot),
        };

        // Tự cuộn tới đảo hiện tại khi mở app.
        if (!_scrolledToCurrent) {
          _scrolledToCurrent = true;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!_scroll.hasClients) return;
            final cy = centers[currentId]?.dy ?? totalHeight;
            final target = (cy - constraints.maxHeight * 0.55)
                .clamp(0.0, _scroll.position.maxScrollExtent);
            _scroll.jumpTo(target);
          });
        }

        final media = MediaQuery.of(context);
        final hudHeight = media.padding.top + HomeHud.barHeight;
        final dockHeight = HomeDock.barHeight + media.padding.bottom;
        final coins = ref.watch(coinsProvider).maybeWhen(
              data: (c) => c,
              orElse: () => 0,
            );
        final streak = ref.watch(streakProvider).valueOrNull;
        final quests = ref.watch(todayQuestsProvider).valueOrNull ?? const [];
        final hasClaimable = quests.any((q) => q.claimable);
        final unfinishedQuests = unfinishedQuestCount(quests);
        final hasUnopenedBottle =
            (ref.watch(unopenedBottleProvider).value ?? 0) > 0;
        final hasUnseenBadge = (ref.watch(unseenBadgeProvider).value ?? 0) > 0;
        final hasNewShopItems =
            (ref.watch(newShopItemsProvider).value ?? const <String>{})
                .isNotEmpty;
        final hudAvatar = _hudAvatar();

        return Stack(
          children: [
            // Biển phủ toàn màn hình phía sau bản đồ: khi cuộn hết
            // lên/xuống, vùng quanh HUD/dock vẫn là biển theo chủ
            // đề đang dùng, không lộ trắng.
            Positioned.fill(
              child: CustomPaint(
                size: Size.infinite,
                painter: _SeaBackdropPainter(themeId: mapTheme.id),
              ),
            ),
            SingleChildScrollView(
              controller: _scroll,
              padding: EdgeInsets.only(
                top: hudHeight + 8,
                bottom: dockHeight + 16,
              ),
              child: SizedBox(
                height: totalHeight,
                width: width,
                child: Stack(
                  children: [
                    RepaintBoundary(
                      child: CustomPaint(
                        size: Size(width, totalHeight),
                        painter: _SeaPainter(
                          centers: [
                            for (final id in order)
                              if (centers.containsKey(id)) centers[id]!,
                          ],
                          dashOn: layout.dashOn,
                          dashOff: layout.dashOff,
                          pathWidth: layout.pathWidth,
                          themeId: mapTheme.id,
                        ),
                      ),
                    ),
                    // Lớp phủ chủ đề (hoàng hôn/đêm sao): trên biển,
                    // dưới đảo và thuyền (F7 mục 7C.4).
                    if (mapTheme.id != defaultMapThemeId)
                      Positioned.fill(
                        child: AnimatedBuilder(
                          animation: _bounce,
                          builder: (context, _) => MapThemeOverlay(
                            themeId: mapTheme.id,
                            t: reduceEffects ? 0 : _bounce.value * 1.4,
                          ),
                        ),
                      ),
                    for (final meta in catalog)
                      if (layout.spotFor(meta.id) != null)
                        _islandWidget(
                          context,
                          meta: meta,
                          spot: layout.spotFor(meta.id)!,
                          center: centers[meta.id]!,
                          state: states[meta.id]!,
                          stars: bestStars[meta.id] ?? 0,
                          data: islands[meta.id],
                          width: width,
                          reduceEffects: reduceEffects,
                        ),
                    AnimatedBuilder(
                      animation: _sail,
                      builder: (context, _) {
                        Offset pos;
                        var faceRight = false;
                        if (_sailingTo != null &&
                            centers.containsKey(_sailingTo)) {
                          final idx = order.indexOf(_sailingTo!);
                          final from = idx > 0
                              ? centers[order[idx - 1]]!
                              : centers[currentId]!;
                          faceRight = companionFaceRight(
                              from.dx, centers[_sailingTo]!.dx);
                          pos = _pathPoint(
                              from, centers[_sailingTo]!, _sail.value);
                        } else {
                          final c = centers[currentId]!;
                          pos = Offset(c.dx + width * 0.16, c.dy + 30);
                        }
                        final companion = activeCompanion;
                        return Stack(
                          fit: StackFit.expand,
                          children: [
                            Positioned(
                              left: pos.dx - 28,
                              top: pos.dy - 28,
                              child: IgnorePointer(
                                child: BoatScene(
                                  size: 56,
                                  boat: _boatItem(ref),
                                  outfit: equippedLoadout(
                                    ref.watch(equippedItemsProvider).maybeWhen(
                                          data: (s) => s,
                                          orElse: () => const <String>{},
                                        ),
                                    ref.watch(outfitsProvider).maybeWhen(
                                          data: (l) => l,
                                          orElse: () => const [],
                                        ),
                                    ref.watch(shopItemsProvider).maybeWhen(
                                          data: (l) => l,
                                          orElse: () => const [],
                                        ),
                                  ).outfit,
                                ),
                              ),
                            ),
                            // Bạn đồng hành đi theo thuyền (F7 7C.5):
                            // bạn bơi cạnh thuyền, bạn bay trên thuyền.
                            if (companion != null)
                              Positioned(
                                left: companion.kind == CompanionKind.fly
                                    ? pos.dx + 18
                                    : pos.dx + 14,
                                top: companion.kind == CompanionKind.fly
                                    ? pos.dy - 46
                                    : pos.dy + 6,
                                child: IgnorePointer(
                                  child: CompanionSprite(
                                    companion: companion,
                                    level: activeCompanionLevel,
                                    width: companion.kind == CompanionKind.fly
                                        ? 40
                                        : 44,
                                    faceRight: faceRight,
                                  ),
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: HomeHud(
                stars: totalStars,
                coins: coins,
                streakDays: streak?.current ?? 0,
                streakActiveToday:
                    streak?.lastActive == todayString(DateTime.now()),
                streakDot: hasClaimable,
                menuDot: false,
                onStreakTap: _openStreakProgress,
                onCoinsTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ShopScreen()),
                  );
                },
                onMenuTap: _openMore,
                avatarAsset: hudAvatar.asset,
                profileName: hudAvatar.name,
                profileColor: hudAvatar.color,
                onAvatarTap: _openProfileSwitch,
              ),
            ),
            Positioned(
              left: 16,
              right: 16,
              top: hudHeight + 8,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _TodayCard(
                    currentIslandId: currentId,
                    islands: islands,
                  ),
                  if (ref.watch(dataUpdateNoticeProvider) != null) ...[
                    const SizedBox(height: 8),
                    const DataUpdateNoticeBanner(),
                  ],
                ],
              ),
            ),
            Positioned(
              bottom: 0,
              left: 0,
              right: 0,
              child: HomeDock(
                dots: {
                  DockSlot.quests: hasClaimable,
                  DockSlot.shop: hasNewShopItems,
                  DockSlot.more: hasUnopenedBottle || hasUnseenBadge,
                },
                badges: {DockSlot.quests: unfinishedQuests},
                visibleSlots: const [
                  DockSlot.map,
                  DockSlot.quests,
                  DockSlot.shop,
                  DockSlot.play,
                  DockSlot.more,
                ],
                onSelect: _onDockSelect,
              ),
            ),
            // Đảo Kho Báu v3 (Bí Cảnh Tháng): cổng xoáy bí ẩn
            // ghim cố định mép phải, không cuộn theo bản đồ,
            // không che đảo bài học (anh chốt hướng 26/12/2026).
            Positioned(
              right: 8,
              top: MediaQuery.of(context).size.height * 0.58,
              child: const _TreasurePortal(),
            ),
            // Đảo Sử Địa TEST (27/12/2026): nút ghim mép trái,
            // 40 câu Lịch sử – Địa lí lớp 5 HK1, không tính
            // thành tích thật.
            Positioned(
              left: 8,
              top: MediaQuery.of(context).size.height * 0.58,
              child: GestureDetector(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                      builder: (_) => const SuDiaScreen()),
                ),
                child: Container(
                  width: 84,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF065F5B).withOpacity(0.92),
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                        color: const Color(0xFFFFC94D), width: 1.5),
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('SĐ', style: TextStyle(fontFamily: 'Baloo2', fontSize: 24, fontWeight: FontWeight.bold, color: Color(0xFFFFE9A8))),
                      Text('Đảo Sử Địa',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontFamily: 'Nunito',
                              color: Color(0xFFFFE9A8),
                              fontSize: 12,
                              fontWeight: FontWeight.bold)),
                      Text('TEST',
                          style: TextStyle(
                              fontFamily: 'Nunito',
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.bold)),
                    ],
                  ),
                ),
              ),
            ),
            Positioned(
              right: 24,
              bottom: dockHeight + 16,
              child: BottleWidget(
                hasUnopened: hasUnopenedBottle,
                onTap: () => _onBottleTap(context),
              ),
            ),
            if (_speech != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: dockHeight + 16,
                child: SpeechBubble(
                  mood: MascotMood.neutral,
                  text: _speech!,
                ),
              ),
            // Tuyết rơi theo event (phase event) — phủ bản đồ,
            // không chặn chạm; giảm hiệu ứng thì tắt.
            if (!reduceEffects &&
                (ref.watch(eventThemeProvider).valueOrNull?.snowfall ?? false))
              const Positioned.fill(child: Snowfall()),
            // Xe tuần lộc bay qua đảo theo event: chu kỳ 25–35 giây,
            // không chặn chạm; giảm hiệu ứng thì tắt.
            if (!reduceEffects &&
                ref.watch(eventThemeProvider).valueOrNull?.reindeer != null)
              Positioned.fill(
                child: ReindeerFlyby(
                  assetPath:
                      ref.watch(eventThemeProvider).valueOrNull!.reindeer!,
                ),
              ),
            // Thanh xem thử: chạm để thoát, về món đang dùng thật.
            if (trialLabel != null)
              Positioned(
                left: 16,
                right: 16,
                bottom: dockHeight + 16,
                child: Center(
                  child: MapTrialBar(
                    label: trialLabel,
                    onExit: _exitTrial,
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  /// Điểm trên đường cong chữ S giữa hai đảo tại tỉ lệ [t].
  Offset _pathPoint(Offset a, Offset b, double t) {
    final midY = (a.dy + b.dy) / 2;
    final c1 = Offset(a.dx, midY);
    final c2 = Offset(b.dx, midY);
    final u = 1 - t;
    return Offset(
      u * u * u * a.dx +
          3 * u * u * t * c1.dx +
          3 * u * t * t * c2.dx +
          t * t * t * b.dx,
      u * u * u * a.dy +
          3 * u * u * t * c1.dy +
          3 * u * t * t * c2.dy +
          t * t * t * b.dy,
    );
  }

  Widget _islandWidget(
    BuildContext context, {
    required IslandMeta meta,
    required MapIslandSpot spot,
    required Offset center,
    required IslandDisplayState state,
    required int stars,
    required IslandData? data,
    required double width,
    required bool reduceEffects,
  }) {
    final spriteSize = (width * 0.4 * spot.scale).clamp(110.0, 190.0);
    final isSailTarget = _sailingTo == meta.id;
    Widget sprite = IslandSprite(
      islandId: meta.id,
      colorValue: meta.colorValue,
      state: state,
      size: spriteSize,
    );
    if (state == IslandDisplayState.current && !reduceEffects) {
      sprite = AnimatedBuilder(
        animation: _bounce,
        builder: (context, child) => Transform.translate(
          offset: Offset(0, -4 * _bounce.value),
          child: child,
        ),
        child: sprite,
      );
    }

    final showFog = state == IslandDisplayState.locked || isSailTarget;
    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          alignment: Alignment.center,
          clipBehavior: Clip.none,
          children: [
            sprite,
            // Cờ cắm trên đảo đã đạt ≥1 sao (F8 mục 5).
            if (stars >= 1)
              Positioned(
                right: spriteSize * 0.08,
                top: -spriteSize * 0.18,
                child: IgnorePointer(
                  child: IslandFlag(
                    size: spriteSize * 0.38,
                    flagAsset: _flagAsset(ref),
                    phase: meta.order * 0.7,
                    animate: !reduceEffects,
                  ),
                ),
              ),
            if (showFog)
              AnimatedBuilder(
                animation: _sail,
                builder: (context, _) {
                  final opacity =
                      isSailTarget ? (1 - _sail.value).clamp(0.0, 1.0) : 1.0;
                  return Opacity(
                    opacity: opacity,
                    child: Container(
                      width: spriteSize * 0.95,
                      height: spriteSize * 0.62,
                      decoration: BoxDecoration(
                        gradient: RadialGradient(
                          colors: [
                            GameColors.fog.withOpacity(0.95),
                            GameColors.fog.withOpacity(0.0),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            if (state == IslandDisplayState.locked)
              const Icon(Icons.lock, color: Color(0xFF78909C), size: 30),
          ],
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.9),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            state == IslandDisplayState.mystery
                ? '${meta.title} · Sắp có'
                : meta.title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: GameColors.ink,
            ),
          ),
        ),
        if (state == IslandDisplayState.completed)
          StarRow(stars: stars, size: 18),
      ],
    );

    Widget tappable = GestureDetector(
      onTap: () {
        switch (state) {
          case IslandDisplayState.current:
          case IslandDisplayState.completed:
            if (data != null) {
              // Vào đảo là rời bản đồ — hết xem thử.
              _exitTrial();
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => IslandScreen(meta: meta, data: data),
                ),
              );
            }
          case IslandDisplayState.locked:
            setState(() {
              _shakeIslandId = meta.id;
              _shakeCount++;
            });
            _say('Hoàn thành đảo trước để mở nhé!');
          case IslandDisplayState.mystery:
            _say('Đảo này sắp mở rồi!');
        }
      },
      child: content,
    );

    if (_shakeIslandId == meta.id) {
      tappable = _IslandShake(key: ValueKey(_shakeCount), child: tappable);
    }

    return Positioned(
      left: center.dx - spriteSize / 2,
      top: center.dy - spriteSize / 2,
      width: spriteSize,
      child: tappable,
    );
  }

  /// Thuyền đang dùng trong cửa hàng (F8: cảnh linh vật trên thuyền).
  ShopItem _boatItem(WidgetRef ref) {
    final equipped = ref.watch(equippedItemsProvider).maybeWhen(
          data: (s) => s,
          orElse: () => const <String>{},
        );
    final items = ref.watch(shopItemsProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <ShopItem>[],
        );
    for (final id in ['boat_gold', 'boat_star', 'boat_wood']) {
      if (equipped.contains(id)) {
        for (final i in items) {
          if (i.id == id) return i;
        }
      }
    }
    for (final i in items) {
      if (i.id == 'boat_wood') return i;
    }
    return const ShopItem(
      id: 'boat_wood',
      name: 'Thuyền gỗ',
      slot: 'boat',
      price: 0,
      asset: 'assets/images/items/boat_wood.webp',
      anchorX: 0.5,
      anchorY: 0.5,
      anchorScale: 1,
      rideCx: 0.44,
      rideHullY: 0.705,
      rideK: 0.56,
      rideFeet: 0.8,
    );
  }

  /// Cờ đang dùng (null = cờ mặc định vẽ bằng code).
  String? _flagAsset(WidgetRef ref) {
    final equipped = ref.watch(equippedItemsProvider).maybeWhen(
          data: (s) => s,
          orElse: () => const <String>{},
        );
    final items = ref.watch(shopItemsProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <ShopItem>[],
        );
    for (final i in items) {
      if (i.slot == 'flag' && equipped.contains(i.id)) return i.asset;
    }
    return null;
  }
}

class _TodayCard extends ConsumerWidget {
  const _TodayCard({required this.currentIslandId, required this.islands});

  final String currentIslandId;
  final Map<String, IslandData> islands;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(dueReviewCountProvider).maybeWhen(
          data: (c) => c,
          orElse: () => 0,
        );
    final data = islands[currentIslandId];
    final done = ref.watch(doneLessonsProvider(currentIslandId)).maybeWhen(
          data: (s) => s,
          orElse: () => const <String>{},
        );
    final weak = weakestSkill(ref.watch(skillStatsProvider).maybeWhen(
          data: (s) => s,
          orElse: () => const <SkillStat>[],
        ));

    String title;
    String subtitle;
    VoidCallback? onTap;
    if (due > 0) {
      title = 'Hôm nay ôn lại $due câu nhé!';
      subtitle = 'Các câu này đến hạn ôn rồi.';
      onTap = () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const ReviewScreen()),
          );
    } else if (data != null) {
      Lesson? nextLesson;
      for (final l in data.lessonsOnly) {
        if (!done.contains(l.lessonId)) {
          nextLesson = l;
          break;
        }
      }
      if (nextLesson != null) {
        title = 'Hôm nay học: ${nextLesson.title}';
        subtitle = 'Bài tiếp theo trên đảo ${data.title}.';
        onTap = () {
          final meta = islandCatalog.firstWhere((m) => m.id == currentIslandId);
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => IslandScreen(meta: meta, data: data),
            ),
          );
        };
      } else {
        title = 'Đảo này học xong rồi!';
        subtitle = 'Thử thách để mở đảo mới nhé.';
        onTap = () {
          final meta = islandCatalog.firstWhere((m) => m.id == currentIslandId);
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => IslandScreen(meta: meta, data: data),
            ),
          );
        };
      }
    } else {
      return const SizedBox.shrink();
    }

    // Trang trí theo event (phase event): viền màu event + ảnh
    // trang trí góc thẻ; event đóng thì thẻ như thường.
    final theme = ref.watch(eventThemeProvider).valueOrNull;
    final borderColor = theme?.cardBorderColor != null
        ? Color(theme!.cardBorderColor!)
        : GameColors.accent;
    final cardDecor = theme?.cardDecor;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFFFFF3D6), Colors.white],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: borderColor, width: 3),
            boxShadow: [
              BoxShadow(
                color: GameColors.seaDeep.withOpacity(0.25),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                child: Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(
                        color: GameColors.seaDeep,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.school,
                          color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            style: const TextStyle(
                              fontFamily: 'Baloo2',
                              fontSize: 17,
                              fontWeight: FontWeight.bold,
                              color: GameColors.ink,
                            ),
                          ),
                          Text(
                            weak != null && due == 0
                                ? '$subtitle Cần luyện thêm: ${prettySkillName(weak.skill)}.'
                                : subtitle,
                            style: TextStyle(
                              fontSize: 13,
                              color: GameColors.ink.withOpacity(0.72),
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      width: 34,
                      height: 34,
                      decoration: const BoxDecoration(
                        color: GameColors.accent,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.arrow_forward,
                          size: 18, color: Colors.white),
                    ),
                  ],
                ),
              ),
              if (cardDecor != null)
                Positioned(
                  top: -14,
                  right: 10,
                  child: IgnorePointer(
                    child: GameImage(
                      assetPath: cardDecor,
                      width: 52,
                      height: 52,
                      fallback: const SizedBox.shrink(),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IslandShake extends StatefulWidget {
  const _IslandShake({super.key, required this.child});

  final Widget child;

  @override
  State<_IslandShake> createState() => _IslandShakeState();
}

class _IslandShakeState extends State<_IslandShake>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        final t = _controller.value;
        return Transform.translate(
          offset: Offset(sin(t * pi * 4) * 6 * (1 - t), 0),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Vẽ nền biển (gradient theo chủ đề + họa tiết sóng lặp) — dùng
/// chung cho biển trong nội dung cuộn của bản đồ và lớp biển phủ
/// toàn màn hình phía sau.
void _drawSeaBase(Canvas canvas, Size size, String themeId) {
  final rect = Offset.zero & size;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: seaGradientFor(themeId),
      ).createShader(rect),
  );

  // Họa tiết sóng lặp.
  final wave = Paint()
    ..color = Colors.white.withOpacity(0.16)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.5
    ..strokeCap = StrokeCap.round;
  const stepX = 64.0;
  const stepY = 56.0;
  var row = 0;
  for (var y = 20.0; y < size.height; y += stepY, row++) {
    for (var x = (row.isEven ? 10.0 : 42.0); x < size.width; x += stepX) {
      canvas.drawArc(
        Rect.fromLTWH(x, y, 26, 12),
        pi,
        pi,
        false,
        wave,
      );
    }
  }
}

/// Biển phủ toàn màn hình phía sau bản đồ (chỉ gradient + sóng,
/// không đường nét đứt/đảo): vùng quanh HUD/dock khi cuộn hết
/// vẫn là biển, không lộ trắng.
class _SeaBackdropPainter extends CustomPainter {
  _SeaBackdropPainter({required this.themeId});

  final String themeId;

  @override
  void paint(Canvas canvas, Size size) => _drawSeaBase(canvas, size, themeId);

  @override
  bool shouldRepaint(_SeaBackdropPainter old) => old.themeId != themeId;
}

/// Nền biển: gradient + họa tiết sóng + đường thuyền nét đứt.
/// Màu biển đổi theo chủ đề bản đồ (F7 mục 7C.4).
class _SeaPainter extends CustomPainter {
  _SeaPainter({
    required this.centers,
    required this.dashOn,
    required this.dashOff,
    required this.pathWidth,
    this.themeId = defaultMapThemeId,
  });

  final List<Offset> centers;
  final double dashOn;
  final double dashOff;
  final double pathWidth;
  final String themeId;

  @override
  void paint(Canvas canvas, Size size) {
    _drawSeaBase(canvas, size, themeId);

    // Đường thuyền nét đứt nối các đảo theo thứ tự.
    if (centers.length < 2) return;
    final path = Path()..moveTo(centers.first.dx, centers.first.dy);
    for (var i = 1; i < centers.length; i++) {
      final a = centers[i - 1];
      final b = centers[i];
      final midY = (a.dy + b.dy) / 2;
      path.cubicTo(a.dx, midY, b.dx, midY, b.dx, b.dy);
    }
    final dashPaint = Paint()
      ..color = Colors.white.withOpacity(0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = pathWidth
      ..strokeCap = StrokeCap.round;
    for (final metric in path.computeMetrics()) {
      var dist = 0.0;
      while (dist < metric.length) {
        final end = min(dist + dashOn, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), dashPaint);
        dist += dashOn + dashOff;
      }
    }
  }

  @override
  bool shouldRepaint(_SeaPainter old) =>
      old.centers != centers || old.themeId != themeId;
}


/// Cổng lốc xoáy Đảo Kho Báu ghim mép phải bản đồ chính: 23 ngày đầu
/// tháng mờ nhẹ tích năng lượng, 7 ngày cuối bừng sáng đếm
/// ngược, chạm vào mở màn Đảo Kho Báu riêng.
class _TreasurePortal extends StatelessWidget {
  const _TreasurePortal();

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final event = DateTime(now.year, now.month + 1, 0);
    final days = DateTime(event.year, event.month, event.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inDays;
    // 3 trạng thái lốc xoáy: bình thường (>7 ngày), đếm ngược
    // (1–7 ngày), đến ngày mở (hôm nay). Từ khi bắt đầu đếm
    // ngược bấm vào được map Đảo Kho Báu, ngày thi thuyền mới
    // vào thi được (anh chốt 26/12/2026).
    final open = days <= 7;
    final asset = days <= 0
        ? 'assets/images/treasure_portal_open.webp'
        : days <= 7
            ? 'assets/images/treasure_portal_countdown.webp'
            : 'assets/images/treasure_portal_idle.webp';
    final label = days <= 0
        ? 'Đảo Kho Báu · Hôm nay!'
        : days <= 7
            ? 'Đảo Kho Báu · Còn $days ngày'
            : 'Đảo Kho Báu';
    return GestureDetector(
      onTap: () {
        if (open) {
          Navigator.of(context).push(
            PageRouteBuilder<void>(
              transitionDuration: const Duration(milliseconds: 300),
              pageBuilder: (_, __, ___) => const TreasureIslandScreen(),
              transitionsBuilder: (_, animation, __, child) {
                return FadeTransition(
                  opacity: animation,
                  child: ScaleTransition(
                    scale: Tween<double>(begin: 0.92, end: 1)
                        .animate(animation),
                    child: child,
                  ),
                );
              },
            ),
          );
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                  'Cổng Đảo Kho Báu đang tích tụ năng lượng. Quay lại sau $days ngày nhé!'),
            ),
          );
        }
      },
      child: SizedBox(
        width: 96,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Opacity(
              opacity: days > 7 ? 0.85 : 1,
              child: Image.asset(
                asset,
                width: 92,
                height: 92,
                fit: BoxFit.contain,
              ),
            ),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFF3B1D5E).withOpacity(0.88),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: open
                        ? const Color(0xFFFFC94D)
                        : const Color(0xFF9B8AC4),
                    width: 1.5),
              ),
              child: Text(
                label,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Nunito',
                  color: Color(0xFFFFE9A8),
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
