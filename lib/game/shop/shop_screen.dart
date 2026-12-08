import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../services/avatar_logic.dart';
import '../../services/database_service.dart';
import '../../services/event_shop_logic.dart';
import '../../services/profile_logic.dart';
import '../../services/shop_new_logic.dart';
import '../../theme/game_theme.dart';
import '../effects/coin_fly.dart';
import '../game_image.dart';
import '../mascot/mascot_controller.dart';
import '../mascot/outfit_mascot.dart';
import '../mascot/outfits.dart';
import '../map/companion_logic.dart';
import '../map/map_theme_logic.dart';
import '../minigame/event_logic.dart';
import 'avatar_card.dart';
import 'loadout.dart';
import 'market_logic.dart';
import 'new_item_chip.dart';
import 'piggy_logic.dart';
import 'shop_7c_widgets.dart';
import 'shop_decor_widgets.dart';
import 'shop_items.dart';
import 'shop_stage.dart';

/// Cửa hàng «Sạp của Cáo» (F8 mục 6 + F9 mục 2): một sân khấu hợp
/// nhất luôn hiện trang phục + thuyền + cờ; chạm thẻ chỉ thay đúng
/// phần của nhóm đó trong bộ đồ đang thử.
class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

enum _Group {
  noel,
  outfits,
  boats,
  flags,
  mapThemes,
  companions,
  avatars,
  mine
}

class _ShopScreenState extends ConsumerState<ShopScreen>
    with SingleTickerProviderStateMixin {
  _Group _group = _Group.outfits;
  Loadout? _preview;
  String? _selectedId;

  /// Vật phẩm mới của lần mở này (gắn dấu «Mới» trong lần mở này,
  /// sau đó đã đánh dấu đã xem để chấm đỏ trên dock tắt).
  Set<String> _newItemIds = const {};
  final _controller = MascotController();
  late final AnimationController _coinShake;
  bool _converted = false;

  /// Cuộn toàn trang (phương án C): sân khấu gập đi khi cuộn
  /// xuống, hàng chip dính trên cùng.
  final _scrollController = ScrollController();

  /// Gợi ý «Vuốt lên xem thêm» ở đầu trang khi lưới còn nội dung
  /// phía dưới; cuộn rồi hoặc lưới ngắn thì ẩn.
  bool _showScrollHint = false;

  @override
  void initState() {
    super.initState();
    _coinShake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    _scrollController.addListener(_updateScrollHint);
    WidgetsBinding.instance.addPostFrameCallback((_) => _convertOldData());
    WidgetsBinding.instance.addPostFrameCallback((_) => _markShopSeen());
  }

  void _updateScrollHint() {
    if (!_scrollController.hasClients) return;
    final pos = _scrollController.position;
    final show = pos.pixels < 24 && pos.maxScrollExtent > 160;
    if (show != _showScrollHint && mounted) {
      setState(() => _showScrollHint = show);
    }
  }

  /// Đổi tab khi đang cuộn sâu: nhảy về đầu lưới (sân khấu vẫn
  /// gập) để không lạc giữa lưới của tab mới; đang ở đầu trang
  /// thì giữ nguyên vị trí.
  void _selectGroup(_Group group, double stageExtent) {
    setState(() => _group = group);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      if (_scrollController.offset > stageExtent) {
        _scrollController.jumpTo(stageExtent);
      }
      _updateScrollHint();
    });
  }

  /// Đọc vật phẩm mới TRƯỚC (để gắn dấu «Mới» trong lần mở này),
  /// rồi đánh dấu đã xem toàn bộ danh mục + làm mới chấm đỏ dock.
  Future<void> _markShopSeen() async {
    final catalog = await ref.read(shopCatalogIdsProvider.future);
    final db = ref.read(databaseProvider);
    final seen = await db.seenShopItemIds();
    final fresh = newShopItemIds(catalog, seen);
    await db.markShopItemsSeen(catalog);
    if (!mounted) return;
    setState(() => _newItemIds = fresh);
    ref.read(progressRefreshProvider.notifier).state++;
  }

  @override
  void dispose() {
    _controller.dispose();
    _coinShake.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// Chuyển đổi dữ liệu cũ (F8 mục 2.4.6): tặng bộ đã đủ món lẻ.
  Future<void> _convertOldData() async {
    if (_converted) return;
    _converted = true;
    final db = ref.read(databaseProvider);
    final outfits = await ref.read(outfitsProvider.future);
    final owned = await db.ownedItemIds();
    final gifted = giftedOutfits(outfits, owned);
    for (final o in gifted) {
      await db.grantItem(o.ownedId);
    }
    if (gifted.isNotEmpty && mounted) {
      ref.read(progressRefreshProvider.notifier).state++;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              'Con có thêm trang phục ${gifted.map((o) => o.name).join(', ')}!'),
        ),
      );
    }
  }

  Map<String, int> _itemPrices(List<ShopItem> items) =>
      {for (final i in items) i.id: i.price};

  /// Món có điều kiện đảo: chưa qua boss đảo đó (bestStars < 1)
  /// thì chưa mua được (vẫn xem trước được).
  bool _isLocked(ShopItem item, Map<String, IslandProgress> progress) {
    final island = item.unlockIsland;
    if (island == null) return false;
    return (progress[island]?.bestStars ?? 0) < 1;
  }

  Loadout _equipped(
      List<Outfit> outfits, List<ShopItem> items, Set<String> equipped) {
    return equippedLoadout(equipped, outfits, items);
  }

  Future<void> _syncPreview() async {
    final db = ref.read(databaseProvider);
    final outfits = ref.read(outfitsProvider).valueOrNull ?? const [];
    final items = ref.read(shopItemsProvider).valueOrNull ?? const [];
    final equipped = await db.equippedItemIds();
    if (!mounted) return;
    setState(() => _preview = _equipped(outfits, items, equipped));
  }

  /// Bấm mua khi thiếu xu (F9 mục 3.2 cantAfford): linh vật buồn
  /// rồi nghĩ, ví xu rung, bong bóng «Cần thêm N xu nhé!».
  void _cantAfford(int missing) {
    _controller.play(MascotState.cantAfford,
        bubbleText: 'Cần thêm $missing xu nhé!');
    _coinShake.forward(from: 0);
  }

  Future<void> _buyOutfit(Outfit outfit, int price) async {
    final db = ref.read(databaseProvider);
    final ok = await db.buyItem(outfit.ownedId, price);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Chưa đủ xu — luyện thêm để kiếm xu nhé!')),
      );
      return;
    }
    ref.read(soundServiceProvider).playBuy();
    final outfits = ref.read(outfitsProvider).valueOrNull ?? const [];
    await db.equipOnly(outfit.ownedId, [for (final o in outfits) o.ownedId]);
    await _afterBuy(outfit.ownedId);
    await _syncPreview();
    _controller.play(MascotState.bought, outfit: outfit);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã mua trang phục ${outfit.name}!')),
      );
    }
  }

  Future<void> _buyItem(ShopItem item, {int? priceOverride}) async {
    final progress = ref.read(islandProgressProvider).valueOrNull ?? const {};
    if (_isLocked(item, progress)) return;
    final price = priceOverride ?? item.price;
    final db = ref.read(databaseProvider);
    if (price == 0) {
      await db.grantItem(item.id);
    } else {
      final ok = await db.buyItem(item.id, price);
      if (!mounted) return;
      if (!ok) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Chưa đủ xu — luyện thêm để kiếm xu nhé!')),
        );
        return;
      }
      ref.read(soundServiceProvider).playBuy();
    }
    final items = ref.read(shopItemsProvider).valueOrNull ?? const [];
    await db.equipOnly(item.id, slotItemIds(items, item));
    await _afterBuy(item.id);
    await _syncPreview();
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã mua ${item.name}!')),
      );
    }
  }

  /// Sau khi mua xong một món: nếu đó là món ước mơ thì ghi nhận
  /// «đạt ước mơ» (huy hiệu Người tiết kiệm) + bỏ chọn ước mơ.
  Future<void> _afterBuy(String boughtId) async {
    final db = ref.read(databaseProvider);
    final wishId = await db.wishItemId();
    if (wishId == boughtId) {
      await db.bumpBadgeCounter('wish_achieved');
      await db.setWishItemId(null);
    }
    ref.read(progressRefreshProvider.notifier).state++;
    await checkBadges(ref);
  }

  /// Chạm ♡ trên thẻ: chọn/bỏ chọn món làm ước mơ (chỉ món chưa có).
  Future<void> _toggleWish(String id) async {
    final db = ref.read(databaseProvider);
    final current = await db.wishItemId();
    await db.setWishItemId(current == id ? null : id);
    ref.read(soundServiceProvider).playTap();
    ref.read(progressRefreshProvider.notifier).state++;
  }

  /// Mở bảng Ống heo (F7 7C.2).
  Future<void> _openPiggy() async {
    final db = ref.read(databaseProvider);
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, ref2, _) {
          final piggy = ref2.watch(piggyProvider).valueOrNull ??
              (balance: 0, lastInterestWeek: null);
          final coinsNow = ref2.watch(coinsProvider).valueOrNull ?? 0;
          final now = DateTime.now();
          return PiggySheet(
            balance: piggy.balance,
            coins: coinsNow,
            interestDue: piggyInterestDue(now, piggy.lastInterestWeek),
            onDeposit: (amount) async {
              await db.piggyDeposit(amount);
              ref.read(progressRefreshProvider.notifier).state++;
            },
            onWithdraw: (amount) async {
              await db.piggyWithdraw(amount);
              ref.read(progressRefreshProvider.notifier).state++;
            },
            onClaimInterest: () async {
              final got = await db.claimPiggyInterest(
                  weekKey(now), piggyInterest(piggy.balance));
              if (got > 0) ref.read(soundServiceProvider).playCoin();
              ref.read(progressRefreshProvider.notifier).state++;
            },
          );
        },
      ),
    );
  }

  /// Mở hộp tính tiền Chợ đảo cho món đang giảm giá (F7 7C.1).
  Future<void> _openMarketDeal(MarketDeal deal, Object target) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => MarketBuyDialog(
        deal: deal,
        onBuyDiscounted: () {
          Navigator.of(ctx).pop();
          if (target is Outfit) {
            _buyOutfit(target, deal.salePrice);
          } else if (target is ShopItem) {
            _buyItem(target, priceOverride: deal.salePrice);
          }
        },
        onBuyOriginal: () {
          Navigator.of(ctx).pop();
          if (target is Outfit) {
            _buyOutfit(target, deal.entry.price);
          } else if (target is ShopItem) {
            _buyItem(target);
          }
        },
      ),
    );
  }

  Future<void> _equipOutfit(Outfit outfit, bool equipped) async {
    final db = ref.read(databaseProvider);
    if (equipped) {
      await db.unequip(outfit.ownedId);
    } else {
      final outfits = ref.read(outfitsProvider).valueOrNull ?? const [];
      await db.equipOnly(outfit.ownedId, [for (final o in outfits) o.ownedId]);
      _controller.play(MascotState.tryOn, outfit: outfit);
    }
    ref.read(progressRefreshProvider.notifier).state++;
    await _syncPreview();
  }

  Future<void> _equipItem(ShopItem item, bool equipped) async {
    final db = ref.read(databaseProvider);
    if (equipped) {
      await db.unequip(item.id);
    } else {
      if (item.price == 0) await db.grantItem(item.id);
      final items = ref.read(shopItemsProvider).valueOrNull ?? const [];
      await db.equipOnly(item.id, slotItemIds(items, item));
    }
    ref.read(progressRefreshProvider.notifier).state++;
    await _syncPreview();
  }

  /// Mua chủ đề bản đồ (F7 mục 7C.4) rồi dùng luôn.
  Future<void> _buyTheme(MapTheme theme) async {
    final db = ref.read(databaseProvider);
    final ok = await db.buyItem(themeOwnedId(theme.id), theme.price);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Chưa đủ xu — luyện thêm để kiếm xu nhé!')),
      );
      return;
    }
    ref.read(soundServiceProvider).playBuy();
    await db.setMapThemeId(theme.id);
    ref.read(progressRefreshProvider.notifier).state++;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Bản đồ đổi sang ${theme.name} rồi!')),
      );
    }
  }

  /// Dùng một chủ đề đã có (chủ đề mặc định thì xóa lựa chọn).
  Future<void> _useTheme(MapTheme theme) async {
    final db = ref.read(databaseProvider);
    await db.setMapThemeId(theme.isDefault ? null : theme.id);
    ref.read(soundServiceProvider).playTap();
    ref.read(progressRefreshProvider.notifier).state++;
  }

  /// Mua/nâng cấp bạn đồng hành (F7 mục 7C.5). Mua lần đầu thì
  /// bạn đi theo thuyền luôn.
  Future<void> _upgradeCompanion(Companion companion, int level) async {
    final price = nextCompanionPrice(companion, level);
    if (price == null) return;
    final db = ref.read(databaseProvider);
    final next = await db.upgradeCompanion(companion.id, price);
    if (!mounted) return;
    if (next == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Chưa đủ xu — luyện thêm để kiếm xu nhé!')),
      );
      return;
    }
    ref.read(soundServiceProvider).playBuy();
    if (next == 1) {
      await db.setActiveCompanionId(companion.id);
    }
    ref.read(progressRefreshProvider.notifier).state++;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
            content: Text(next == 1
                ? '${companion.name} đi theo con rồi!'
                : '${companion.name} lên cấp $next!')),
      );
    }
  }

  /// Chọn bạn đang đi theo thuyền (chỉ một bạn một lúc).
  Future<void> _setActiveCompanion(Companion companion) async {
    final db = ref.read(databaseProvider);
    await db.setActiveCompanionId(companion.id);
    ref.read(soundServiceProvider).playTap();
    ref.read(progressRefreshProvider.notifier).state++;
  }

  /// Mua ảnh đại diện (Đợt 4 — avatar hồ sơ) rồi dùng luôn.
  /// Avatar không tham gia Chợ đảo/Ước mơ nên không qua _afterBuy.
  Future<void> _buyAvatar(AvatarDef def) async {
    final db = ref.read(databaseProvider);
    final ok = await db.buyItem(def.ownedId, def.price);
    if (!mounted) return;
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Chưa đủ xu — luyện thêm để kiếm xu nhé!')),
      );
      return;
    }
    ref.read(soundServiceProvider).playBuy();
    await db.setAvatarId(def.id);
    ref.read(progressRefreshProvider.notifier).state++;
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã mua ảnh đại diện ${def.name}!')),
      );
    }
  }

  /// Dùng một ảnh đại diện đã có (gồm 2 avatar cáo miễn phí).
  Future<void> _useAvatar(AvatarDef def) async {
    final db = ref.read(databaseProvider);
    await db.setAvatarId(def.id);
    ref.read(soundServiceProvider).playTap();
    ref.read(progressRefreshProvider.notifier).state++;
  }

  /// Xem thử chủ đề bản đồ chưa mua: áp tạm lên bản đồ thật
  /// (provider bộ nhớ, không trừ xu, không lưu DB) rồi về bản đồ.
  void _trialTheme(MapTheme theme) {
    ref.read(soundServiceProvider).playTap();
    ref.read(trialThemeIdProvider.notifier).state = theme.id;
    Navigator.of(context).pop();
  }

  /// Xem thử bạn đồng hành chưa mua: bạn đi theo thuyền ở cấp 1
  /// trên bản đồ thật (provider bộ nhớ, không trừ xu, không lưu).
  void _trialCompanion(Companion companion) {
    ref.read(soundServiceProvider).playTap();
    ref.read(trialCompanionIdProvider.notifier).state = companion.id;
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final coins = ref.watch(coinsProvider).maybeWhen(
          data: (c) => c,
          orElse: () => 0,
        );
    // Event Noel: theme có hậu tố mùa đông thì mở bán đồ Noel.
    final eventTheme =
        ref.watch(eventThemeProvider).valueOrNull ?? const EventTheme();
    final noelActive = noelEventActive(eventTheme);
    final noelSeason = ref.watch(eventSeasonProvider).valueOrNull;
    final owned = ref.watch(ownedItemsProvider).maybeWhen(
          data: (s) => s,
          orElse: () => const <String>{},
        );
    final equipped = ref.watch(equippedItemsProvider).maybeWhen(
          data: (s) => s,
          orElse: () => const <String>{},
        );
    final outfits = ref.watch(outfitsProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <Outfit>[],
        );
    // Đợt 4 bước 3: cửa hàng chỉ hiện trang phục hợp giới tính hồ
    // sơ đang chọn (bộ chung + bộ đúng giới tính). Danh sách đầy đủ
    // vẫn dùng để tra bộ đang mặc/mua nên bộ đang mặc không hợp giới
    // tính (vd phụ huynh vừa đổi giới tính hồ sơ) vẫn hiện đúng trên
    // sân khấu, không lỗi; mặc bộ khác là thay thế như thường.
    final profile = ref.watch(activeProfileProvider).valueOrNull;
    final visibleOutfits =
        outfitsForGender(outfits, profile?.gender ?? genderBoy);
    final items = ref.watch(shopItemsProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <ShopItem>[],
        );
    final islandProgress = ref.watch(islandProgressProvider).maybeWhen(
          data: (m) => m,
          orElse: () => const <String, IslandProgress>{},
        );
    // F7 mục 7C.4–7C.5: chủ đề bản đồ + bạn đồng hành.
    final themes = ref.watch(mapThemesProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <MapTheme>[],
        );
    final activeThemeId = ref.watch(mapThemeIdProvider).valueOrNull;
    final companions = ref.watch(companionDefsProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <Companion>[],
        );
    final companionLevels =
        ref.watch(companionLevelsProvider).valueOrNull ?? const {};
    final activeCompanionId = ref.watch(activeCompanionIdProvider).valueOrNull;
    // Đợt 4 — avatar hồ sơ: danh mục + avatar đang dùng của bé.
    final avatarDefs = ref.watch(avatarDefsProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <AvatarDef>[],
        );
    final currentAvatarId = resolveAvatarId(
      avatarDefs,
      gender: profile?.gender ?? genderBoy,
      chosenId: ref.watch(profileAvatarIdProvider).valueOrNull,
      ownedIds: owned,
    );
    final boats = items.where((i) => i.slot == 'boat').toList();
    final flags = items.where((i) => i.slot == 'flag').toList();
    _preview ??= _equipped(outfits, items, equipped);
    final preview = _preview!;
    final defaultBoat = boats.firstWhere(
      (b) => b.id == 'boat_wood',
      orElse: () => boats.isEmpty
          ? const ShopItem(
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
            )
          : boats.first,
    );
    // Phương án C «cuộn gập sân khấu» (anh duyệt 08/12): thẻ sân
    // khấu cao 216dp, viên thuốc Ước mơ nổi chồng mép dưới (lòi
    // xuống 26dp), huy hiệu Noel nổi góc trái trên sân khấu.
    const stageHeight = 216.0;
    const wishOverlap = 26.0;

    // F7 mục 7C: món ước mơ + 3 món giảm giá Chợ đảo tuần này.
    // Món event chỉ vào Chợ đảo khi event đang mở (kẻo hộp tính
    // tiền trỏ tới món đã ẩn khỏi gian hàng sau khi event đóng).
    final wishId = ref.watch(wishItemProvider).valueOrNull;
    final catalog = <MarketEntry>[
      for (final o in visibleOutfits)
        if (o.event == null || noelActive)
          MarketEntry(
            id: o.ownedId,
            name: o.name,
            price: outfitPriceFor(o, owned, _itemPrices(items)),
          ),
      for (final i in [...boats, ...flags])
        if (i.event == null || noelActive)
          MarketEntry(id: i.id, name: i.name, price: i.price),
    ];
    final deals = pickWeeklyDeals(catalog, owned, weekKey(DateTime.now()));
    final dealById = {for (final d in deals) d.entry.id: d};
    MarketEntry? wishEntry;
    for (final e in catalog) {
      if (e.id == wishId) wishEntry = e;
    }
    final showWish = wishEntry != null && !owned.contains(wishEntry.id);
    // Chiều cao phần sân khấu trong vùng cuộn (đệm trên 4 + thẻ
    // 216 + phần viên thuốc lòi xuống): cuộn qua mốc này là sân
    // khấu gập hết, chỉ còn hàng chip dính trên cùng.
    final stageExtent = 4 + stageHeight + (showWish ? wishOverlap : 0);
    // Hàng chip dính: cao theo cỡ chữ hệ thống để không tràn khi
    // bé/phụ huynh phóng chữ x1.3.
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final chipsExtent = 16 + 44 * textScale.clamp(1.0, 1.6);
    // Lưới đổi tab làm chiều dài cuộn thay đổi: kiểm lại gợi ý
    // «Vuốt lên xem thêm» sau khi layout xong.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _updateScrollHint();
    });

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Expanded(
                    child: Text(
                      'Sạp của Cáo',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontWeight: FontWeight.w800,
                        fontSize: 22,
                        color: GameColors.ink,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.savings,
                        size: 28, color: GameColors.accent),
                    tooltip: 'Ống heo',
                    onPressed: _openPiggy,
                  ),
                  AnimatedBuilder(
                    animation: _coinShake,
                    builder: (_, child) {
                      final u = _coinShake.value;
                      final dx = _coinShake.isAnimating
                          ? 4 * math.sin(2 * math.pi * 3 * u) * (1 - u)
                          : 0.0;
                      return Transform.translate(
                          offset: Offset(dx, 0), child: child);
                    },
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CoinWidget(size: 22),
                        const SizedBox(width: 4),
                        Text('$coins',
                            style: const TextStyle(
                                fontSize: 17, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Stack(
                children: [
                  CustomScrollView(
                    controller: _scrollController,
                    // Giữ sân khấu sống khi cuộn xuống cuối lưới
                    // (không dựng lại, thuyền không trượt vào lại).
                    cacheExtent: 1500,
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              Padding(
                                padding: EdgeInsets.only(
                                    bottom: showWish ? wishOverlap : 0),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(24),
                                  child: SizedBox(
                                    height: stageHeight,
                                    child: ShopStage(
                                      preview: preview,
                                      controller: _controller,
                                      defaultBoat: defaultBoat,
                                    ),
                                  ),
                                ),
                              ),
                              if (noelActive)
                                Positioned(
                                  right: 12,
                                  top: 12,
                                  child: NoelEventBadge(
                                    endDate: noelSeason?.endDate ?? '',
                                    onTap: () =>
                                        _selectGroup(_Group.noel, stageExtent),
                                  ),
                                ),
                              if (showWish)
                                Positioned(
                                  left: 8,
                                  right: 8,
                                  bottom: 0,
                                  child: WishPill(
                                    itemName: wishEntry.name,
                                    price: wishEntry.price,
                                    coins: coins,
                                    onTap: () {
                                      // Chạm viên thuốc: chọn luôn món
                                      // ước mơ để xem/mua.
                                      for (final o in visibleOutfits) {
                                        if (o.ownedId == wishEntry!.id) {
                                          setState(() {
                                            _selectedId = o.ownedId;
                                            _preview = _preview!.withOutfit(o);
                                          });
                                          _controller.play(MascotState.tryOn,
                                              outfit: o);
                                          return;
                                        }
                                      }
                                      for (final i in [...boats, ...flags]) {
                                        if (i.id == wishEntry!.id) {
                                          setState(() {
                                            _selectedId = i.id;
                                            _preview = i.slot == 'boat'
                                                ? _preview!.withBoat(i)
                                                : _preview!.withFlag(i);
                                          });
                                          _controller.play(MascotState.browse);
                                          return;
                                        }
                                      }
                                    },
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                      SliverPersistentHeader(
                        pinned: true,
                        delegate: _ChipsHeaderDelegate(
                          extent: chipsExtent,
                          background: Theme.of(context).scaffoldBackgroundColor,
                          child: _chips(noelActive, stageExtent),
                        ),
                      ),
                      _gridSliver(
                          outfits,
                          visibleOutfits,
                          items,
                          owned,
                          equipped,
                          coins,
                          islandProgress,
                          dealById,
                          wishId,
                          themes,
                          activeThemeId,
                          companions,
                          companionLevels,
                          activeCompanionId,
                          avatarDefs,
                          currentAvatarId,
                          noelActive),
                    ],
                  ),
                  // Gợi ý vuốt lên ở đầu trang khi lưới còn nội
                  // dung phía dưới; cuộn rồi thì mờ đi.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 10,
                    child: IgnorePointer(
                      child: AnimatedOpacity(
                        opacity: _showScrollHint ? 1 : 0,
                        duration: const Duration(milliseconds: 200),
                        child: Center(
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(14, 2, 14, 6),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.92),
                              borderRadius: BorderRadius.circular(999),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.12),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.keyboard_arrow_up,
                                    size: 18, color: GameColors.seaDeep),
                                Text(
                                  'Vuốt lên xem thêm',
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: GameColors.seaDeep,
                                    height: 1.1,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            _bottomBar(
                outfits,
                items,
                owned,
                equipped,
                coins,
                islandProgress,
                dealById,
                wishId,
                themes,
                activeThemeId,
                companions,
                companionLevels,
                activeCompanionId,
                avatarDefs,
                currentAvatarId),
          ],
        ),
      ),
    );
  }

  Widget _chips(bool noelActive, double stageExtent) {
    final defs = <(_Group, String, IconData?)>[
      // Chip Noel chỉ hiện khi event mở; món đã mua vẫn vào
      // được qua tab «Của tớ» sau khi event đóng.
      if (noelActive) (_Group.noel, 'Noel', Icons.ac_unit),
      (_Group.outfits, 'Trang phục', null),
      (_Group.boats, 'Thuyền', null),
      (_Group.flags, 'Cờ', null),
      (_Group.mapThemes, 'Bản đồ', null),
      (_Group.companions, 'Bạn đồng hành', null),
      (_Group.avatars, 'Ảnh đại diện', null),
      (_Group.mine, 'Của tớ', null),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          for (final (g, label, icon) in defs) ...[
            ChoiceChip(
              label: icon == null
                  ? Text(label)
                  : Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(icon, size: 18),
                        const SizedBox(width: 4),
                        Text(label),
                      ],
                    ),
              selected: _group == g,
              onSelected: (_) => _selectGroup(g, stageExtent),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  /// Lưới item dạng sliver trong CustomScrollView toàn trang
  /// (phương án C): cuộn cùng sân khấu, hàng chip dính trên cùng.
  Widget _gridSliver(
      List<Outfit> outfits,
      List<Outfit> visibleOutfits,
      List<ShopItem> items,
      Set<String> owned,
      Set<String> equipped,
      int coins,
      Map<String, IslandProgress> islandProgress,
      Map<String, MarketDeal> dealById,
      String? wishId,
      List<MapTheme> themes,
      String? activeThemeId,
      List<Companion> companions,
      Map<String, int> companionLevels,
      String? activeCompanionId,
      List<AvatarDef> avatarDefs,
      String currentAvatarId,
      bool noelActive) {
    final prices =
        _itemPrices(ref.read(shopItemsProvider).valueOrNull ?? const []);
    final inNoelTab = _group == _Group.noel;
    // Nhãn «Noel» chỉ ở các tab nhóm thường (tab Noel và tab
    // «Của tớ» không cần vì đã rõ là đồ Noel/đồ của mình).
    final showEventLabel = _group != _Group.noel && _group != _Group.mine;
    bool eventVisible(String? event, bool owned) =>
        eventShopItemVisible(event, eventActive: noelActive, owned: owned);
    final equippedOutfit = _equipped(outfits,
            ref.read(shopItemsProvider).valueOrNull ?? const [], equipped)
        .outfit;
    final cells = <Widget>[];
    bool showOutfit(Outfit o) =>
        (_group == _Group.outfits &&
            eventVisible(o.event, owned.contains(o.ownedId))) ||
        (inNoelTab &&
            o.event == noelEventId &&
            eventVisible(o.event, owned.contains(o.ownedId))) ||
        (_group == _Group.mine && owned.contains(o.ownedId));
    bool showItem(ShopItem i) =>
        (((_group == _Group.boats && i.slot == 'boat') ||
                (_group == _Group.flags && i.slot == 'flag')) &&
            eventVisible(i.event, owned.contains(i.id) || i.price == 0)) ||
        (inNoelTab &&
            i.event == noelEventId &&
            eventVisible(i.event, owned.contains(i.id) || i.price == 0)) ||
        (_group == _Group.mine && (owned.contains(i.id) || i.price == 0));

    for (final o in visibleOutfits.where(showOutfit)) {
      final price = outfitPriceFor(o, owned, prices);
      cells.add(_card(
        image: o.assetFor(MascotMood.happy),
        name: o.name,
        rarity: o.rarity,
        owned: owned.contains(o.ownedId),
        equipped: equipped.contains(o.ownedId),
        selected: _selectedId == o.ownedId,
        price: price,
        coins: coins,
        deal: dealById[o.ownedId],
        isNew: _newItemIds.contains(o.ownedId),
        isEvent: showEventLabel && o.event == noelEventId,
        isWish: wishId == o.ownedId,
        onWishTap:
            owned.contains(o.ownedId) ? null : () => _toggleWish(o.ownedId),
        onTap: () {
          if (_selectedId == o.ownedId) {
            setState(() {
              _selectedId = null;
              _preview = _preview!.withOutfit(equippedOutfit);
            });
            _controller.play(MascotState.tryOn, outfit: equippedOutfit);
          } else {
            setState(() {
              _selectedId = o.ownedId;
              _preview = _preview!.withOutfit(o);
            });
            _controller.play(MascotState.tryOn, outfit: o);
          }
        },
      ));
    }
    // Thuyền + cờ + món event slot khác (vd mũ tuần lộc slot
    // 'hat'): trước đây lưới chỉ duyệt thuyền/cờ nên mũ tuần lộc
    // không hiện ở tab nào dù là 1 trong 6 món Noel.
    final gridItems = items
        .where((i) => i.slot == 'boat' || i.slot == 'flag' || i.event != null)
        .toList();
    for (final i in gridItems.where(showItem)) {
      cells.add(_card(
        image: i.asset,
        name: i.name,
        rarity: 'common',
        owned: owned.contains(i.id) || i.price == 0,
        equipped: equipped.contains(i.id),
        selected: _selectedId == i.id,
        price: i.price,
        coins: coins,
        locked: !owned.contains(i.id) && _isLocked(i, islandProgress),
        deal: dealById[i.id],
        isNew: _newItemIds.contains(i.id),
        isEvent: showEventLabel && i.event == noelEventId,
        isWish: wishId == i.id,
        onWishTap: (owned.contains(i.id) || i.price == 0)
            ? null
            : () => _toggleWish(i.id),
        onTap: () {
          final eq = _equipped(outfits,
              ref.read(shopItemsProvider).valueOrNull ?? const [], equipped);
          setState(() {
            if (_selectedId == i.id) {
              _selectedId = null;
              // Bỏ chọn: sân khấu về món đang trang bị thật.
              if (i.slot == 'boat') {
                _preview = _preview!.withBoat(eq.boat);
              } else if (i.slot == 'flag') {
                _preview = _preview!.withFlag(eq.flag);
              } else if (i.isMascotItem) {
                ShopItem? equippedAcc;
                for (final a in eq.accessories) {
                  if (a.slot == i.slot) equippedAcc = a;
                }
                _preview =
                    _preview!.restoreAccessorySlot(i.slot, equippedAcc);
              }
            } else {
              _selectedId = i.id;
              if (i.slot == 'boat') {
                _preview = _preview!.withBoat(i);
              } else if (i.slot == 'flag') {
                _preview = _preview!.withFlag(i);
              } else if (i.isMascotItem) {
                // Mũ/phụ kiện: đội thử lên đầu cáo trên sân khấu.
                _preview = _preview!.withAccessory(i);
              }
            }
          });
          _controller.play(MascotState.browse);
        },
      ));
    }
    // F7 mục 7C.4: chủ đề bản đồ.
    bool showTheme(MapTheme t) =>
        (_group == _Group.mapThemes &&
            eventVisible(t.event, ownsMapTheme(t, owned))) ||
        (inNoelTab &&
            t.event == noelEventId &&
            eventVisible(t.event, ownsMapTheme(t, owned))) ||
        (_group == _Group.mine && ownsMapTheme(t, owned));
    for (final t in themes.where(showTheme)) {
      cells.add(MapThemeCard(
        theme: t,
        isNew: _newItemIds.contains(t.id),
        isEvent: showEventLabel && t.event == noelEventId,
        owned: ownsMapTheme(t, owned),
        active: (activeThemeId ?? defaultMapThemeId) == t.id,
        selected: _selectedId == t.id,
        coins: coins,
        onTap: () =>
            setState(() => _selectedId = _selectedId == t.id ? null : t.id),
        // Chưa sở hữu thì xem thử được trên bản đồ thật.
        onTrialTap: ownsMapTheme(t, owned) ? null : () => _trialTheme(t),
      ));
    }
    // F7 mục 7C.5: bạn đồng hành.
    bool showCompanion(Companion c) =>
        (_group == _Group.companions &&
            eventVisible(c.event, (companionLevels[c.id] ?? 0) > 0)) ||
        (inNoelTab &&
            c.event == noelEventId &&
            eventVisible(c.event, (companionLevels[c.id] ?? 0) > 0)) ||
        (_group == _Group.mine && (companionLevels[c.id] ?? 0) > 0);
    for (final c in companions.where(showCompanion)) {
      cells.add(CompanionCard(
        companion: c,
        isNew: _newItemIds.contains(c.id),
        isEvent: showEventLabel && c.event == noelEventId,
        level: companionLevels[c.id] ?? 0,
        active: activeCompanionId == c.id,
        selected: _selectedId == c.id,
        coins: coins,
        onTap: () =>
            setState(() => _selectedId = _selectedId == c.id ? null : c.id),
        // Chưa có bạn (cấp 0) thì xem thử được trên bản đồ thật.
        onTrialTap:
            (companionLevels[c.id] ?? 0) > 0 ? null : () => _trialCompanion(c),
      ));
    }
    // Đợt 4 — avatar hồ sơ: 2 avatar cáo miễn phí luôn có sẵn,
    // 6 avatar mua bằng xu. Không vào Chợ đảo/Ước mơ.
    bool showAvatar(AvatarDef a) =>
        _group == _Group.avatars ||
        (_group == _Group.mine && ownsAvatar(a, owned));
    final avatarColor = profileColor(ref.watch(activeProfileIdProvider));
    for (final a in avatarDefs.where(showAvatar)) {
      cells.add(AvatarCard(
        def: a,
        isNew: _newItemIds.contains(a.ownedId),
        owned: ownsAvatar(a, owned),
        active: currentAvatarId == a.id,
        selected: _selectedId == a.ownedId,
        coins: coins,
        color: avatarColor,
        onTap: () => setState(
            () => _selectedId = _selectedId == a.ownedId ? null : a.ownedId),
      ));
    }
    if (cells.isEmpty) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('Chưa có món nào ở đây — mua món đầu tiên nào!',
                textAlign: TextAlign.center, style: TextStyle(fontSize: 16)),
          ),
        ),
      );
    }
    return SliverPadding(
      padding: const EdgeInsets.all(12),
      sliver: SliverGrid.count(
        crossAxisCount: 3,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        // 0,80 + ảnh 44dp: tên món 2 dòng vừa ô ở khổ 360dp
        // (0,82 + ảnh 52 cũ bị cao hơn ô ~7px).
        childAspectRatio: 0.80,
        children: cells,
      ),
    );
  }

  Widget _card({
    required String image,
    required String name,
    required String rarity,
    required bool owned,
    required bool equipped,
    required bool selected,
    required int price,
    required int coins,
    required VoidCallback onTap,
    bool locked = false,
    MarketDeal? deal,
    bool isWish = false,
    VoidCallback? onWishTap,
    bool isNew = false,
    bool isEvent = false,
  }) {
    final bg = switch (rarity) {
      'rare' => GameColors.seaLight.withOpacity(0.25),
      'epic' => GameColors.sand,
      _ => GameColors.fog,
    };
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? GameColors.accent : Colors.grey.shade300,
            width: selected ? 3 : 1,
          ),
        ),
        padding: const EdgeInsets.all(8),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            // FittedBox như thẻ chủ đề/bạn đồng hành: màn hẹp +
            // chữ to thì nội dung co nhẹ thay vì tràn ô lưới.
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GameImage(
                      assetPath: image,
                      width: 44,
                      height: 44,
                      fallback: const Icon(Icons.star,
                          size: 40, color: GameColors.seaDeep)),
                  const SizedBox(height: 6),
                  Text(
                    name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 4),
                  if (equipped)
                    const Text('Đang dùng',
                        style: TextStyle(
                            fontSize: 12,
                            color: GameColors.correct,
                            fontWeight: FontWeight.bold))
                  else if (locked)
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.lock, size: 16, color: GameColors.mystery),
                        SizedBox(width: 3),
                        Text('Khóa', style: TextStyle(fontSize: 12)),
                      ],
                    )
                  else if (owned)
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle,
                            size: 16, color: GameColors.correct),
                        SizedBox(width: 3),
                        Text('Đã có', style: TextStyle(fontSize: 12)),
                      ],
                    )
                  else if (deal != null)
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            '$price',
                            style: const TextStyle(
                              fontSize: 12,
                              color: GameColors.mystery,
                              decoration: TextDecoration.lineThrough,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const CoinWidget(size: 14),
                          const SizedBox(width: 3),
                          Text(
                            '${deal.salePrice}',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: coins >= deal.salePrice
                                  ? GameColors.correct
                                  : Colors.grey,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CoinWidget(size: 14),
                        const SizedBox(width: 3),
                        Text('$price',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color:
                                  coins >= price ? GameColors.ink : Colors.grey,
                            )),
                      ],
                    ),
                ],
              ),
            ),
            // Nhãn xếp dọc góc trên-trái: «Mới» trên cùng, rồi
            // «Noel», rồi giảm giá — không đè hàng giá ở đáy thẻ
            // như vị trí cũ của nhãn «Mới» (phương án C).
            if (isNew)
              const Positioned(
                left: -4,
                top: -4,
                child: NewItemChip(),
              ),
            if (isEvent)
              Positioned(
                left: -4,
                top: isNew ? 22 : -4,
                child: const EventItemChip(),
              ),
            if (deal != null && !owned && !locked)
              Positioned(
                left: -4,
                top: -4 + 26 * ((isNew ? 1 : 0) + (isEvent ? 1 : 0)),
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: GameColors.accent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '−${deal.percent}%',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            if (onWishTap != null)
              Positioned(
                right: -6,
                top: -6,
                child: IconButton(
                  onPressed: onWishTap,
                  icon: Icon(
                    isWish ? Icons.favorite : Icons.favorite_border,
                    size: 24,
                    color: GameColors.accent,
                  ),
                  tooltip: isWish ? 'Bỏ ước mơ' : 'Ước mơ',
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar(
      List<Outfit> outfits,
      List<ShopItem> items,
      Set<String> owned,
      Set<String> equipped,
      int coins,
      Map<String, IslandProgress> islandProgress,
      Map<String, MarketDeal> dealById,
      String? wishId,
      List<MapTheme> themes,
      String? activeThemeId,
      List<Companion> companions,
      Map<String, int> companionLevels,
      String? activeCompanionId,
      List<AvatarDef> avatarDefs,
      String currentAvatarId) {
    final prices = _itemPrices(items);
    Widget? button;
    final sel = _selectedId;
    if (sel != null) {
      Outfit? outfit;
      for (final o in outfits) {
        if (o.ownedId == sel) outfit = o;
      }
      ShopItem? item;
      for (final i in items) {
        if (i.id == sel) item = i;
      }
      final deal = dealById[sel];
      final isWish = wishId == sel;
      if (outfit != null) {
        final isOwned = owned.contains(outfit.ownedId);
        final isEquipped = equipped.contains(outfit.ownedId);
        final price = outfitPriceFor(outfit, owned, prices);
        button = isOwned
            ? FilledButton(
                onPressed: () => _equipOutfit(outfit!, isEquipped),
                child: Text(isEquipped ? 'Cởi ra' : 'Mặc vào',
                    style: const TextStyle(fontSize: 18)),
              )
            : deal != null
                ? FilledButton.icon(
                    onPressed: () => _openMarketDeal(deal, outfit!),
                    icon: const CoinWidget(size: 20),
                    label: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Chợ đảo: tính giá −${deal.percent}%',
                        style: const TextStyle(fontSize: 18),
                      ),
                    ),
                  )
                : FilledButton.icon(
                    onPressed: coins >= price
                        ? () => _buyOutfit(outfit!, price)
                        : () => _cantAfford(price - coins),
                    icon: const CoinWidget(size: 20),
                    label: Text(
                      coins >= price
                          ? 'Mua — $price xu'
                          : 'Còn thiếu ${price - coins} xu',
                      style: const TextStyle(fontSize: 18),
                    ),
                  );
        if (!isOwned) {
          button = _withWishButton(button, outfit.ownedId, isWish);
        }
      } else if (item != null) {
        final isOwned = owned.contains(item.id) || item.price == 0;
        final isEquipped = equipped.contains(item.id);
        button = isOwned
            ? FilledButton(
                onPressed: () => _equipItem(item!, isEquipped),
                child: Text(isEquipped ? 'Tháo ra' : 'Dùng món này',
                    style: const TextStyle(fontSize: 18)),
              )
            : _isLocked(item, islandProgress)
                ? const BossLockButton(
                    text: 'Đánh bại boss Tàu Ma ở đảo 6 để mở khóa!')
                : deal != null
                    ? FilledButton.icon(
                        onPressed: () => _openMarketDeal(deal, item!),
                        icon: const CoinWidget(size: 20),
                        label: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            'Chợ đảo: tính giá −${deal.percent}%',
                            style: const TextStyle(fontSize: 18),
                          ),
                        ),
                      )
                    : FilledButton.icon(
                        onPressed: coins >= item.price
                            ? () => _buyItem(item!)
                            : () => _cantAfford(item!.price - coins),
                        icon: const CoinWidget(size: 20),
                        label: Text(
                          coins >= item.price
                              ? 'Mua — ${item.price} xu'
                              : 'Còn thiếu ${item.price - coins} xu',
                          style: const TextStyle(fontSize: 18),
                        ),
                      );
        if (!isOwned && !_isLocked(item, islandProgress)) {
          button = _withWishButton(button, item.id, isWish);
        }
      } else {
        // F7 mục 7C.4–7C.5: chủ đề bản đồ / bạn đồng hành.
        MapTheme? theme;
        for (final t in themes) {
          if (t.id == sel) theme = t;
        }
        Companion? companion;
        for (final c in companions) {
          if (c.id == sel) companion = c;
        }
        if (theme != null) {
          final isOwned = ownsMapTheme(theme, owned);
          final isActive = (activeThemeId ?? defaultMapThemeId) == theme.id;
          button = isActive
              ? const FilledButton(
                  onPressed: null,
                  child: Text('Đang dùng chủ đề này',
                      style: TextStyle(fontSize: 18)),
                )
              : isOwned
                  ? FilledButton(
                      onPressed: () => _useTheme(theme!),
                      child: const Text('Dùng chủ đề này',
                          style: TextStyle(fontSize: 18)),
                    )
                  : FilledButton.icon(
                      onPressed: coins >= theme.price
                          ? () => _buyTheme(theme!)
                          : () => _cantAfford(theme!.price - coins),
                      icon: const CoinWidget(size: 20),
                      label: Text(
                        coins >= theme.price
                            ? 'Mua — ${theme.price} xu'
                            : 'Còn thiếu ${theme.price - coins} xu',
                        style: const TextStyle(fontSize: 18),
                      ),
                    );
        } else if (companion != null) {
          final level = companionLevels[companion.id] ?? 0;
          final price = nextCompanionPrice(companion, level);
          final isActive = activeCompanionId == companion.id;
          final upgradeButton = price == null
              ? const FilledButton(
                  onPressed: null,
                  child:
                      Text('Đã cấp cao nhất!', style: TextStyle(fontSize: 18)),
                )
              : FilledButton.icon(
                  onPressed: coins >= price
                      ? () => _upgradeCompanion(companion!, level)
                      : () => _cantAfford(price - coins),
                  icon: const CoinWidget(size: 20),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      coins >= price
                          ? (level == 0
                              ? 'Mua bạn — $price xu'
                              : 'Nâng cấp ${level + 1} — $price xu')
                          : 'Còn thiếu ${price - coins} xu',
                      style: const TextStyle(fontSize: 18),
                    ),
                  ),
                );
          button = (level > 0 && !isActive)
              ? Row(
                  children: [
                    Expanded(child: upgradeButton),
                    const SizedBox(width: 8),
                    SizedBox(
                      height: 56,
                      child: FilledButton.tonal(
                        onPressed: () => _setActiveCompanion(companion!),
                        child: const Text('Đi theo tớ',
                            style: TextStyle(fontSize: 16)),
                      ),
                    ),
                  ],
                )
              : upgradeButton;
        } else {
          // Đợt 4 — avatar hồ sơ (không vào Chợ đảo/Ước mơ).
          AvatarDef? avatar;
          for (final a in avatarDefs) {
            if (a.ownedId == sel) avatar = a;
          }
          if (avatar != null) {
            final isActive = currentAvatarId == avatar.id;
            final isOwned = ownsAvatar(avatar, owned);
            button = isActive
                ? const FilledButton(
                    onPressed: null,
                    child: Text('Đang dùng ảnh này',
                        style: TextStyle(fontSize: 18)),
                  )
                : isOwned
                    ? FilledButton(
                        onPressed: () => _useAvatar(avatar!),
                        child: const Text('Dùng ảnh này',
                            style: TextStyle(fontSize: 18)),
                      )
                    : FilledButton.icon(
                        onPressed: coins >= avatar.price
                            ? () => _buyAvatar(avatar!)
                            : () => _cantAfford(avatar!.price - coins),
                        icon: const CoinWidget(size: 20),
                        label: Text(
                          coins >= avatar.price
                              ? 'Mua — ${avatar.price} xu'
                              : 'Còn thiếu ${avatar.price - coins} xu',
                          style: const TextStyle(fontSize: 18),
                        ),
                      );
          }
        }
      }
    }
    if (button == null) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(height: 56, width: double.infinity, child: button),
      ),
    );
  }

  /// Nút mua kèm nút ♡ «Ước mơ» bên cạnh (F7 7B.2 thanh dưới).
  Widget _withWishButton(Widget buyButton, String id, bool isWish) {
    return Row(
      children: [
        Expanded(child: buyButton),
        const SizedBox(width: 8),
        SizedBox(
          width: 56,
          height: 56,
          child: FilledButton.tonal(
            onPressed: () => _toggleWish(id),
            child: Icon(
              isWish ? Icons.favorite : Icons.favorite_border,
              color: GameColors.accent,
            ),
          ),
        ),
      ],
    );
  }
}

/// Nút khóa ở thanh dưới khi món cần qua boss đảo mới mua được.
class BossLockButton extends StatelessWidget {
  const BossLockButton({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return FilledButton.icon(
      onPressed: null,
      icon: const Icon(Icons.lock),
      label: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, style: const TextStyle(fontSize: 18)),
      ),
    );
  }
}

/// Huy hiệu sự kiện Noel nổi góc phải trên sân khấu (vùng trời
/// trống, không đè đầu cáo ở phía trái — anh chụp ảnh báo che
/// vương miện 08/12): viên thuốc gọn «bông tuyết Noel · đến 2/1»,
/// chạm nhảy sang tab Noel. Ngày kết thúc lấy từ season trên máy
/// 92, không gán cứng ngày. Vùng chạm cao tối thiểu 48dp.
class NoelEventBadge extends StatelessWidget {
  const NoelEventBadge({
    super.key,
    required this.endDate,
    required this.onTap,
  });

  /// Ngày kết thúc season dạng yyyy-MM-dd ('' = chưa rõ ngày).
  final String endDate;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final end = formatEventEndShort(endDate);
    return Material(
      color: const Color(0xFFC62828),
      borderRadius: BorderRadius.circular(999),
      elevation: 3,
      shadowColor: Colors.black.withOpacity(0.25),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(999),
        child: Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.ac_unit, size: 18, color: Colors.white),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  end.isEmpty ? 'Sự kiện Noel' : 'Noel · đến $end',
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                    color: Colors.white,
                    height: 1.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Hàng chip dính trên cùng khi cuộn (phương án C): sân khấu gập
/// đi hết thì chip vẫn ở lại để đổi tab; có bóng đổ nhẹ khi lưới
/// cuộn xuống dưới nó.
class _ChipsHeaderDelegate extends SliverPersistentHeaderDelegate {
  _ChipsHeaderDelegate({
    required this.child,
    required this.extent,
    required this.background,
  });

  final Widget child;
  final double extent;
  final Color background;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
      BuildContext context, double shrinkOffset, bool overlapsContent) {
    return Container(
      height: extent,
      decoration: BoxDecoration(
        color: background,
        boxShadow: overlapsContent
            ? [
                BoxShadow(
                  color: Colors.black.withOpacity(0.10),
                  blurRadius: 6,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      child: Align(alignment: Alignment.centerLeft, child: child),
    );
  }

  @override
  bool shouldRebuild(_ChipsHeaderDelegate old) => true;
}
