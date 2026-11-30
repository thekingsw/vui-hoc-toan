import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../services/database_service.dart';
import '../../theme/game_theme.dart';
import '../effects/coin_fly.dart';
import '../game_image.dart';
import '../mascot/mascot_controller.dart';
import '../mascot/outfit_mascot.dart';
import '../mascot/outfits.dart';
import 'loadout.dart';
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

enum _Group { outfits, boats, flags, mine }

class _ShopScreenState extends ConsumerState<ShopScreen>
    with SingleTickerProviderStateMixin {
  _Group _group = _Group.outfits;
  Loadout? _preview;
  String? _selectedId;
  final _controller = MascotController();
  late final AnimationController _coinShake;
  bool _converted = false;

  @override
  void initState() {
    super.initState();
    _coinShake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 400),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _convertOldData());
  }

  @override
  void dispose() {
    _controller.dispose();
    _coinShake.dispose();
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

  Loadout _equipped(List<Outfit> outfits, List<ShopItem> items,
      Set<String> equipped) {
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
    await db.equipOnly(
        outfit.ownedId, [for (final o in outfits) o.ownedId]);
    ref.read(progressRefreshProvider.notifier).state++;
    await _syncPreview();
    _controller.play(MascotState.bought, outfit: outfit);
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã mua trang phục ${outfit.name}!')),
      );
    }
  }

  Future<void> _buyItem(ShopItem item) async {
    final progress =
        ref.read(islandProgressProvider).valueOrNull ?? const {};
    if (_isLocked(item, progress)) return;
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
    await _syncPreview();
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
    final islandProgress = ref.watch(islandProgressProvider).maybeWhen(
          data: (m) => m,
          orElse: () => const <String, IslandProgress>{},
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
    final stageH = (MediaQuery.of(context).size.height * 0.36)
        .clamp(220.0, double.infinity);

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
            SizedBox(
              height: stageH,
              child: ShopStage(
                preview: preview,
                controller: _controller,
                defaultBoat: defaultBoat,
              ),
            ),
            _chips(),
            Expanded(
                child: _grid(outfits, boats, flags, owned, equipped, coins,
                    islandProgress)),
            _bottomBar(outfits, items, owned, equipped, coins, islandProgress),
          ],
        ),
      ),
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
      List<ShopItem> flags, Set<String> owned, Set<String> equipped, int coins,
      Map<String, IslandProgress> islandProgress) {
    final prices = _itemPrices(
        ref.read(shopItemsProvider).valueOrNull ?? const []);
    final equippedOutfit = _equipped(outfits,
            ref.read(shopItemsProvider).valueOrNull ?? const [], equipped)
        .outfit;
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
        selected: _selectedId == o.ownedId,
        price: price,
        coins: coins,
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
    for (final i in [...boats, ...flags].where(showItem)) {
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
        onTap: () {
          final eq = _equipped(
              outfits, ref.read(shopItemsProvider).valueOrNull ?? const [], equipped);
          setState(() {
            if (_selectedId == i.id) {
              _selectedId = null;
              _preview = i.slot == 'boat'
                  ? Loadout(
                      outfit: _preview!.outfit,
                      boat: eq.boat,
                      flag: _preview!.flag)
                  : Loadout(
                      outfit: _preview!.outfit,
                      boat: _preview!.boat,
                      flag: eq.flag);
            } else {
              _selectedId = i.id;
              _preview = i.slot == 'boat'
                  ? _preview!.withBoat(i)
                  : _preview!.withFlag(i);
            }
          });
          _controller.play(MascotState.browse);
        },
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
    bool locked = false,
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
            GameImage(
                assetPath: image,
                width: 52,
                height: 52,
                fallback: const Icon(Icons.star,
                    size: 44, color: GameColors.seaDeep)),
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
      Set<String> owned, Set<String> equipped, int coins,
      Map<String, IslandProgress> islandProgress) {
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
