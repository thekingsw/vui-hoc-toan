import '../mascot/outfits.dart';
import 'shop_items.dart';

/// Bộ đồ đang hiển thị: trang phục + thuyền + cờ cùng lúc (F9 mục 2.1).
class Loadout {
  const Loadout({required this.outfit, this.boat, this.flag});

  final Outfit outfit;

  /// null = thuyền gỗ mặc định.
  final ShopItem? boat;

  /// null = cờ mặc định vẽ bằng code.
  final ShopItem? flag;

  Loadout withOutfit(Outfit o) => Loadout(outfit: o, boat: boat, flag: flag);
  Loadout withBoat(ShopItem b) => Loadout(outfit: outfit, boat: b, flag: flag);
  Loadout withFlag(ShopItem f) => Loadout(outfit: outfit, boat: boat, flag: f);
}

/// Bộ đồ đang mặc từ các id đã trang bị.
Loadout equippedLoadout(
  Set<String> equippedIds,
  List<Outfit> outfits,
  List<ShopItem> items,
) {
  var outfit = noneOutfit;
  for (final o in outfits) {
    if (equippedIds.contains(o.ownedId)) outfit = o;
  }
  ShopItem? boat;
  ShopItem? flag;
  for (final i in items) {
    if (!equippedIds.contains(i.id)) continue;
    if (i.slot == 'boat') boat = i;
    if (i.slot == 'flag') flag = i;
  }
  return Loadout(outfit: outfit, boat: boat, flag: flag);
}
