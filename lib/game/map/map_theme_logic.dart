// Logic thuần cho chủ đề bản đồ (F7 mục 7C.4): ban ngày (mặc định,
// miễn phí), hoàng hôn, đêm sao. Dữ liệu ở
// assets/config/map_themes.json. Không chạm DB/UI.

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Id chủ đề mặc định (không cần mua).
const String defaultMapThemeId = 'day';

/// Một chủ đề bản đồ.
class MapTheme {
  const MapTheme({
    required this.id,
    required this.name,
    required this.desc,
    required this.price,
  });

  final String id;
  final String name;
  final String desc;
  final int price;

  bool get isDefault => id == defaultMapThemeId;
}

List<MapTheme> parseMapThemes(Map<String, dynamic> json) {
  final out = <MapTheme>[];
  final raw = json['themes'];
  if (raw is List) {
    for (final r in raw) {
      if (r is! Map) continue;
      out.add(MapTheme(
        id: '${r['id'] ?? ''}',
        name: '${r['name'] ?? ''}',
        desc: '${r['desc'] ?? ''}',
        price: (r['price'] as num?)?.toInt() ?? 0,
      ));
    }
  }
  return out;
}

Future<List<MapTheme>> loadMapThemes() async {
  final text = await rootBundle.loadString('assets/config/map_themes.json');
  return parseMapThemes(jsonDecode(text) as Map<String, dynamic>);
}

/// Chủ đề đang dùng từ id lưu trong DB: null hoặc id lạ → ban ngày.
MapTheme resolveMapTheme(List<MapTheme> themes, String? storedId) {
  for (final t in themes) {
    if (t.id == storedId) return t;
  }
  for (final t in themes) {
    if (t.isDefault) return t;
  }
  return const MapTheme(
      id: defaultMapThemeId, name: 'Ban ngày', desc: '', price: 0);
}

/// Đã sở hữu chủ đề chưa: chủ đề mặc định luôn có; chủ đề khác
/// cần nằm trong owned_items.
bool ownsMapTheme(MapTheme theme, Set<String> ownedIds) =>
    theme.isDefault || ownedIds.contains(themeOwnedId(theme.id));

/// Id ghi trong owned_items cho một chủ đề mua bằng xu.
String themeOwnedId(String themeId) => 'theme_$themeId';
