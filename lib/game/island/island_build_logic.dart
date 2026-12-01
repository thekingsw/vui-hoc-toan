// Logic thuần cho «Đảo của tớ» (F7 mục 7C.3): 5 công trình, mỗi
// công trình 3 cấp. Dữ liệu nằm ở assets/config/island_build.json.
// Không chạm DB/UI — test được độc lập.

import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

/// Một công trình trên đảo nhà.
class IslandBuilding {
  const IslandBuilding({
    required this.id,
    required this.name,
    required this.desc,
    required this.prices,
  });

  final String id;
  final String name;
  final String desc;

  /// Giá từng cấp (cấp 1, 2, 3).
  final List<int> prices;

  int get maxLevel => prices.length;
}

List<IslandBuilding> parseIslandBuild(Map<String, dynamic> json) {
  final out = <IslandBuilding>[];
  final raw = json['buildings'];
  if (raw is List) {
    for (final r in raw) {
      if (r is! Map) continue;
      out.add(IslandBuilding(
        id: '${r['id'] ?? ''}',
        name: '${r['name'] ?? ''}',
        desc: '${r['desc'] ?? ''}',
        prices: (r['prices'] as List? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
      ));
    }
  }
  return out;
}

Future<List<IslandBuilding>> loadIslandBuild() async {
  final text = await rootBundle.loadString('assets/config/island_build.json');
  return parseIslandBuild(jsonDecode(text) as Map<String, dynamic>);
}

/// Giá để lên cấp kế tiếp của công trình đang ở [level] (0 = chưa xây).
/// Trả null khi đã cấp tối đa.
int? nextLevelPrice(IslandBuilding building, int level) {
  if (level < 0 || level >= building.prices.length) return null;
  return building.prices[level];
}

/// Có nâng cấp được không (chưa tối đa + đủ xu).
bool canUpgrade(IslandBuilding building, int level, int coins) {
  final price = nextLevelPrice(building, level);
  return price != null && coins >= price;
}

/// Tiến độ đảo theo phần trăm nguyên 0..100: tổng cấp đã xây /
/// tổng cấp tối đa của mọi công trình.
int islandProgressPercent(
  List<IslandBuilding> buildings,
  Map<String, int> levels,
) {
  var built = 0;
  var total = 0;
  for (final b in buildings) {
    total += b.maxLevel;
    final level = levels[b.id] ?? 0;
    built += level > b.maxLevel ? b.maxLevel : level;
  }
  if (total == 0) return 0;
  return (built * 100) ~/ total;
}
