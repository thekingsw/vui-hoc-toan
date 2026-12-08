import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Một món trong cửa hàng (assets/config/shop_items.json — SPEC mục 8, 9).
/// [slot]: hat | eyes | neck | body | pet | boat | flag — mỗi nhóm chỉ
/// mặc được một món một lúc. [anchor] là vị trí đặt lên linh vật
/// (tọa độ chuẩn hóa theo khung linh vật).
class ShopItem {
  const ShopItem({
    required this.id,
    required this.name,
    required this.slot,
    required this.price,
    required this.asset,
    required this.anchorX,
    required this.anchorY,
    required this.anchorScale,
    this.rideCx = 0.5,
    this.rideHullY = 0.7,
    this.rideK = 0.56,
    this.rideFeet = 0.8,
    this.sceneX = 0.78,
    this.sceneScale = 0.62,
    this.unlockIsland,
    this.event,
    this.fitMount,
    this.fitScale,
    this.fitPivotX = 0.5,
    this.fitPivotY = 0.5,
  });

  final String id;
  final String name;
  final String slot;
  final int price;
  final String asset;
  final double anchorX;
  final double anchorY;
  final double anchorScale;

  /// Tham số cảnh «linh vật trên thuyền» (F8 mục 4).
  final double rideCx;
  final double rideHullY;
  final double rideK;
  final double rideFeet;

  /// Tham số cảnh cờ trong cửa hàng (F8 mục 5).
  final double sceneX;
  final double sceneScale;

  /// Đảo phải qua boss (bestStars ≥ 1) mới mua được món này.
  /// Null = mua tự do.
  final String? unlockIsland;

  /// Event bán món này (vd 'noel'); null = bán quanh năm.
  /// Hết event thì ẩn khỏi gian hàng, trừ khi bé đã mua.
  final String? event;

  /// Điểm gắn phụ kiện lên linh vật (trường `fit` trong JSON):
  /// [fitMount] là tên điểm neo trong mascot_anchors.json
  /// (hat/eyes/neck/shoulder), [fitScale] là bề rộng món theo tỉ
  /// lệ khung ảnh linh vật, pivot là điểm trên ảnh món khớp vào
  /// điểm neo. Null = món không gắn lên linh vật (thuyền/cờ).
  final String? fitMount;
  final double? fitScale;
  final double fitPivotX;
  final double fitPivotY;

  /// Món mặc lên linh vật (thuyền + cờ hiển thị ở bản đồ).
  bool get isMascotItem =>
      slot == 'hat' || slot == 'eyes' || slot == 'neck' || slot == 'body' || slot == 'pet';
}

/// Chuẩn hóa trường `event` đọc từ JSON: chỉ giữ chuỗi không
/// rỗng, còn lại (thiếu/lạ) → null = bán quanh năm.
String? _eventOrNull(Object? value) {
  if (value is! String) return null;
  final v = value.trim();
  return v.isEmpty ? null : v;
}

List<ShopItem> parseShopItems(Map<String, dynamic> json) {
  final items = <ShopItem>[];
  final rawItems = json['items'];
  if (rawItems is List) {
    for (final raw in rawItems) {
      if (raw is! Map) continue;
      final anchor = raw['anchor'];
      final fit = raw['fit'];
      final pivot = fit is Map ? fit['pivot'] : null;
      final ride = raw['ride'];
      final scene = raw['scene'];
      double numOf(Object? m, String k, double dflt) =>
          m is Map ? (m[k] as num?)?.toDouble() ?? dflt : dflt;
      items.add(ShopItem(
        id: '${raw['id'] ?? ''}',
        name: '${raw['name'] ?? ''}',
        slot: '${raw['slot'] ?? ''}',
        price: (raw['price'] as num?)?.toInt() ?? 0,
        asset: '${raw['asset'] ?? ''}',
        anchorX: anchor is Map ? (anchor['x'] as num?)?.toDouble() ?? 0.5 : 0.5,
        anchorY: anchor is Map ? (anchor['y'] as num?)?.toDouble() ?? 0.5 : 0.5,
        anchorScale:
            anchor is Map ? (anchor['scale'] as num?)?.toDouble() ?? 0.5 : 0.5,
        rideCx: numOf(ride, 'cx', 0.5),
        rideHullY: numOf(ride, 'hullY', 0.7),
        rideK: numOf(ride, 'k', 0.56),
        rideFeet: numOf(ride, 'feet', 0.8),
        sceneX: numOf(scene, 'x', 0.78),
        sceneScale: numOf(scene, 'scale', 0.62),
        unlockIsland: raw['unlock_island'] as String?,
        event: _eventOrNull(raw['event']),
        fitMount: fit is Map ? fit['mount'] as String? : null,
        fitScale: fit is Map ? (fit['scale'] as num?)?.toDouble() : null,
        fitPivotX:
            pivot is Map ? (pivot['x'] as num?)?.toDouble() ?? 0.5 : 0.5,
        fitPivotY:
            pivot is Map ? (pivot['y'] as num?)?.toDouble() ?? 0.5 : 0.5,
      ));
    }
  }
  return items;
}

Future<List<ShopItem>> loadShopItems() async {
  final text = await rootBundle.loadString('assets/config/shop_items.json');
  return parseShopItems(jsonDecode(text) as Map<String, dynamic>);
}

/// Các món cùng nhóm với [item] (để tháo khi mặc món khác cùng nhóm).
List<String> slotItemIds(List<ShopItem> items, ShopItem item) =>
    items.where((i) => i.slot == item.slot).map((i) => i.id).toList();
