// Logic thuần: vật phẩm cửa hàng nào là «mới» với bé — có trong
// danh mục hiện tại nhưng chưa nằm trong tập đã xem (bảng
// shop_seen). Bé chưa vào cửa hàng lần nào thì tập đã xem rỗng:
// coi như chưa có gì mới (lần vào đầu tiên sẽ gieo tập đã xem
// bằng toàn bộ danh mục lúc đó, từ đợt cập nhật sau mới có dấu).

/// Tập id vật phẩm mới = danh mục trừ đã xem. [seenIds] rỗng →
/// trả rỗng (chưa gieo, tránh mọi món đều thành «mới» lần đầu).
Set<String> newShopItemIds(Set<String> catalogIds, Set<String> seenIds) {
  if (seenIds.isEmpty) return const {};
  return catalogIds.difference(seenIds);
}
