import '../mascot/outfits.dart';
import 'shop_items.dart';

/// Bộ đồ đang hiển thị: trang phục + phụ kiện (mũ/kính/khăn...)
/// + thuyền + cờ cùng lúc (F9 mục 2.1).
class Loadout {
  const Loadout({
    required this.outfit,
    this.boat,
    this.flag,
    this.accessories = const [],
  });

  final Outfit outfit;

  /// null = thuyền gỗ mặc định.
  final ShopItem? boat;

  /// null = cờ mặc định vẽ bằng code.
  final ShopItem? flag;

  /// Phụ kiện đang đội/mặc trên linh vật, mỗi slot tối đa một món.
  final List<ShopItem> accessories;

  Loadout withOutfit(Outfit o) =>
      Loadout(outfit: o, boat: boat, flag: flag, accessories: accessories);
  Loadout withBoat(ShopItem? b) =>
      Loadout(outfit: outfit, boat: b, flag: flag, accessories: accessories);
  Loadout withFlag(ShopItem? f) =>
      Loadout(outfit: outfit, boat: boat, flag: f, accessories: accessories);

  /// Thử một phụ kiện: thay món cùng slot đang có (nếu có).
  Loadout withAccessory(ShopItem item) => Loadout(
        outfit: outfit,
        boat: boat,
        flag: flag,
        accessories: [
          for (final a in accessories)
            if (a.slot != item.slot) a,
          item,
        ],
      );

  /// Bỏ xem trước phụ kiện của một slot, khôi phục món đang trang
  /// bị của slot đó ([equipped] null = không đội món nào).
  Loadout restoreAccessorySlot(String slot, ShopItem? equipped) => Loadout(
        outfit: outfit,
        boat: boat,
        flag: flag,
        accessories: [
          for (final a in accessories)
            if (a.slot != slot) a,
          if (equipped != null) equipped,
        ],
      );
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
  final accessories = <ShopItem>[];
  for (final i in items) {
    if (!equippedIds.contains(i.id)) continue;
    if (i.slot == 'boat') boat = i;
    if (i.slot == 'flag') flag = i;
    if (i.isMascotItem) accessories.add(i);
  }
  return Loadout(
      outfit: outfit, boat: boat, flag: flag, accessories: accessories);
}
