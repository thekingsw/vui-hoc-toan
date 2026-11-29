import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../theme/game_theme.dart';
import '../effects/coin_fly.dart';
import '../game_image.dart';
import '../map/boat_scene.dart';
import '../mascot/outfit_mascot.dart';
import '../mascot/outfits.dart';
import 'shop_items.dart';

/// Cửa hàng mới (F8 mục 6 + F7 mục 7B): sân khấu xem trước, chip
/// Trang phục / Thuyền / Cờ / Của tớ, chạm là mặc thử, mua xong
/// tự mặc + hoạt cảnh của trang phục.
class ShopScreen extends ConsumerStatefulWidget {
  const ShopScreen({super.key});

  @override
  ConsumerState<ShopScreen> createState() => _ShopScreenState();
}

enum _Group { outfits, boats, flags, mine }

class _ShopScreenState extends ConsumerState<ShopScreen> {
  _Group _group = _Group.outfits;
  Outfit? _tryOutfit;
  ShopItem? _tryBoat;
  ShopItem? _tryFlag;
  final _mascotKey = GlobalKey<OutfitMascotState>();
  bool _converted = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _convertOldData());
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
    await db.equipOnly(
        outfit.ownedId, [for (final o in outfits) o.ownedId]);
    ref.read(progressRefreshProvider.notifier).state++;
    setState(() => _tryOutfit = null);
    _mascotKey.currentState?.changeOutfit(outfit);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã mua trang phục ${outfit.name}!')),
      );
    }
  }

  Future<void> _buyItem(ShopItem item) async {
    final db = ref.read(databaseProvider);
    if (item.price == 0) {
      await db.grantItem(item.id);
    } else {
      final ok = await db.buyItem(item.id, item.price);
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
    ref.read(progressRefreshProvider.notifier).state++;
    setState(() {
      if (item.slot == 'boat') _tryBoat = null;
      if (item.slot == 'flag') _tryFlag = null;
    });
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã mua ${item.name}!')),
      );
    }
  }

  Future<void> _equipOutfit(Outfit outfit, bool equipped) async {
    final db = ref.read(databaseProvider);
    if (equipped) {
      await db.unequip(outfit.ownedId);
    } else {
      final outfits = ref.read(outfitsProvider).valueOrNull ?? const [];
      await db.equipOnly(
          outfit.ownedId, [for (final o in outfits) o.ownedId]);
      _mascotKey.currentState?.changeOutfit(outfit);
    }
    ref.read(progressRefreshProvider.notifier).state++;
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
  }

  @override
  Widget build(BuildContext context) {
    final coins = ref.watch(coinsProvider).maybeWhen(
          data: (c) => c,
          orElse: () => 0,
        );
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
    final items = ref.watch(shopItemsProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <ShopItem>[],
        );
    final boats = items.where((i) => i.slot == 'boat').toList();
    final flags = items.where((i) => i.slot == 'flag').toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            // Bảng gỗ: nút về + tên sạp + xu.
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 8, 16, 4),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                  const Text(
                    'Sạp của Cáo',
                    style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontWeight: FontWeight.w800,
                      fontSize: 22,
                      color: GameColors.ink,
                    ),
                  ),
                  const Spacer(),
                  const CoinWidget(size: 22),
                  const SizedBox(width: 4),
                  Text('$coins',
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.bold)),
                ],
              ),
            ),
            _stage(outfits, boats, flags, equipped),
            _chips(),
            Expanded(child: _grid(outfits, boats, flags, owned, equipped, coins)),
            _bottomBar(outfits, items, owned, equipped, coins),
          ],
        ),
      ),
    );
  }

  ShopItem? _usedBoat(List<ShopItem> boats, Set<String> equipped) {
    for (final b in boats) {
      if (equipped.contains(b.id)) return b;
    }
    for (final b in boats) {
      if (b.id == 'boat_wood') return b;
    }
    return boats.isEmpty ? null : boats.first;
  }

  Widget _stage(List<Outfit> outfits, List<ShopItem> boats,
      List<ShopItem> flags, Set<String> equipped) {
    final h = MediaQuery.of(context).size.height * 0.34;
    Widget content;
    // Sân khấu theo món đang chọn (kể cả ở «Của tớ»); chưa chọn
    // thì theo nhóm đang xem.
    final showBoat = _tryBoat != null || _group == _Group.boats;
    final showFlag = !showBoat && (_tryFlag != null || _group == _Group.flags);
    if (showBoat) {
      final boat = _tryBoat ?? _usedBoat(boats, equipped);
      content = boat == null
          ? const SizedBox.shrink()
          : BoatScene(boat: boat, size: h * 0.92, mood: MascotMood.happy);
    } else if (showFlag) {
      final flag = _tryFlag ??
          (flags.where((f) => equipped.contains(f.id)).firstOrNull);
        content = SizedBox(
          width: h * 1.4,
          height: h * 0.92,
          child: Stack(
            alignment: Alignment.center,
            children: [
              OutfitMascot(
                key: _mascotKey,
                mood: MascotMood.happy,
                size: h * 0.62,
                outfitOverride: _tryOutfit,
              ),
              Positioned(
                left: h * 1.4 * (flag?.sceneX ?? 0.78) - h * 0.2,
                bottom: h * 0.08,
                child: IslandFlag(
                  size: h * 0.62 * (flag?.sceneScale ?? 0.62),
                  flagAsset: flag?.asset,
                ),
              ),
            ],
          ),
        );
    } else {
        content = GestureDetector(
          onTap: () => _mascotKey.currentState?.playRandomEmote(),
          child: OutfitMascot(
            key: _mascotKey,
            mood: MascotMood.happy,
            size: h * 0.72,
            outfitOverride: _tryOutfit,
          ),
        );
    }
    return Container(
      width: double.infinity,
      height: h,
      padding: const EdgeInsets.only(top: 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            GameColors.seaLight.withOpacity(0.35),
            GameColors.seaLight.withOpacity(0.08),
          ],
        ),
      ),
      child: Center(child: content),
    );
  }

  Widget _chips() {
    final defs = <(_Group, String)>[
      (_Group.outfits, 'Trang phục'),
      (_Group.boats, 'Thuyền'),
      (_Group.flags, 'Cờ'),
      (_Group.mine, 'Của tớ'),
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          for (final (g, label) in defs) ...[
            ChoiceChip(
              label: Text(label),
              selected: _group == g,
              onSelected: (_) => setState(() => _group = g),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }

  Widget _grid(List<Outfit> outfits, List<ShopItem> boats,
      List<ShopItem> flags, Set<String> owned, Set<String> equipped, int coins) {
    final prices = _itemPrices(
        ref.read(shopItemsProvider).valueOrNull ?? const []);
    final cells = <Widget>[];
    bool showOutfit(Outfit o) =>
        _group == _Group.outfits ||
        (_group == _Group.mine && owned.contains(o.ownedId));
    bool showItem(ShopItem i) =>
        (_group == _Group.boats && i.slot == 'boat') ||
        (_group == _Group.flags && i.slot == 'flag') ||
        (_group == _Group.mine && (owned.contains(i.id) || i.price == 0));

    for (final o in outfits.where(showOutfit)) {
      final price = outfitPriceFor(o, owned, prices);
      cells.add(_card(
        image: o.assetFor(MascotMood.happy),
        name: o.name,
        rarity: o.rarity,
        owned: owned.contains(o.ownedId),
        equipped: equipped.contains(o.ownedId),
        selected: _tryOutfit?.id == o.id,
        price: price,
        coins: coins,
        onTap: () {
          final trying = _tryOutfit?.id == o.id;
          setState(() => _tryOutfit = trying ? null : o);
          if (!trying) {
            _mascotKey.currentState
                ?.changeOutfit(o, tryOnly: !owned.contains(o.ownedId));
          } else {
            // Bỏ thử: quay về bộ đang mặc.
            var worn = noneOutfit;
            for (final x in outfits) {
              if (equipped.contains(x.ownedId)) worn = x;
            }
            _mascotKey.currentState?.changeOutfit(worn);
          }
        },
      ));
    }
    for (final i in [...boats, ...flags].where(showItem)) {
      final isBoat = i.slot == 'boat';
      cells.add(_card(
        image: i.asset,
        name: i.name,
        rarity: 'common',
        owned: owned.contains(i.id) || i.price == 0,
        equipped: equipped.contains(i.id),
        selected: (isBoat ? _tryBoat?.id : _tryFlag?.id) == i.id,
        price: i.price,
        coins: coins,
        onTap: () => setState(() {
          if (isBoat) {
            _tryBoat = _tryBoat?.id == i.id ? null : i;
          } else {
            _tryFlag = _tryFlag?.id == i.id ? null : i;
          }
        }),
      ));
    }
    if (cells.isEmpty) {
      return const Center(
        child: Text('Chưa có món nào ở đây — mua món đầu tiên nào!',
            style: TextStyle(fontSize: 16)),
      );
    }
    return GridView.count(
      crossAxisCount: 3,
      crossAxisSpacing: 10,
      mainAxisSpacing: 10,
      childAspectRatio: 0.82,
      padding: const EdgeInsets.all(12),
      children: cells,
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
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            GameImage(assetPath: image, width: 52, height: 52, fallback: const Icon(Icons.star, size: 44, color: GameColors.seaDeep)),
            const SizedBox(height: 6),
            Text(
              name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
              maxLines: 2,
            ),
            const SizedBox(height: 4),
            if (equipped)
              const Text('Đang dùng',
                  style: TextStyle(
                      fontSize: 12,
                      color: GameColors.correct,
                      fontWeight: FontWeight.bold))
            else if (owned)
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle, size: 16, color: GameColors.correct),
                  SizedBox(width: 3),
                  Text('Đã có', style: TextStyle(fontSize: 12)),
                ],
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
                        color: coins >= price ? GameColors.ink : Colors.grey,
                      )),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _bottomBar(List<Outfit> outfits, List<ShopItem> items,
      Set<String> owned, Set<String> equipped, int coins) {
    final prices = _itemPrices(items);
    Widget? button;
    final outfit = _tryOutfit;
    final item = _group == _Group.boats
        ? _tryBoat
        : (_group == _Group.flags ? _tryFlag : null);
    if (outfit != null) {
      final isOwned = owned.contains(outfit.ownedId);
      final isEquipped = equipped.contains(outfit.ownedId);
      final price = outfitPriceFor(outfit, owned, prices);
      button = isOwned
          ? FilledButton(
              onPressed: () => _equipOutfit(outfit, isEquipped),
              child: Text(isEquipped ? 'Cởi ra' : 'Mặc vào',
                  style: const TextStyle(fontSize: 18)),
            )
          : FilledButton.icon(
              onPressed: coins >= price ? () => _buyOutfit(outfit, price) : null,
              icon: const CoinWidget(size: 20),
              label: Text(
                coins >= price
                    ? 'Mua — $price xu'
                    : 'Còn thiếu ${price - coins} xu',
                style: const TextStyle(fontSize: 18),
              ),
            );
    } else if (item != null) {
      final isOwned = owned.contains(item.id) || item.price == 0;
      final isEquipped = equipped.contains(item.id);
      button = isOwned
          ? FilledButton(
              onPressed: () => _equipItem(item, isEquipped),
              child: Text(isEquipped ? 'Tháo ra' : 'Dùng món này',
                  style: const TextStyle(fontSize: 18)),
            )
          : FilledButton.icon(
              onPressed: coins >= item.price ? () => _buyItem(item) : null,
              icon: const CoinWidget(size: 20),
              label: Text(
                coins >= item.price
                    ? 'Mua — ${item.price} xu'
                    : 'Còn thiếu ${item.price - coins} xu',
                style: const TextStyle(fontSize: 18),
              ),
            );
    }
    if (button == null) return const SizedBox.shrink();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: SizedBox(height: 56, width: double.infinity, child: button),
      ),
    );
  }
}
