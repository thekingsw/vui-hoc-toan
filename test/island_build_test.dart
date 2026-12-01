// Test logic thuần Đảo của tớ (F7 mục 7C.3) + parse file dữ liệu.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/island/island_build_logic.dart';

void main() {
  test('parseIslandBuild: đọc đúng file assets/config/island_build.json', () {
    final text = File('assets/config/island_build.json').readAsStringSync();
    final buildings =
        parseIslandBuild(jsonDecode(text) as Map<String, dynamic>);
    expect(buildings.length, 5);
    expect(
      buildings.map((b) => b.id),
      [
        'lighthouse',
        'pier',
        'coconut_garden',
        'fish_stall',
        'dolphin_playground',
      ],
    );
    for (final b in buildings) {
      expect(b.prices, [60, 140, 300], reason: b.id);
      expect(b.maxLevel, 3);
      expect(b.name, isNotEmpty);
    }
  });

  test('nextLevelPrice/canUpgrade theo cấp và xu', () {
    const b = IslandBuilding(
        id: 'lighthouse', name: 'Hải đăng', desc: '', prices: [60, 140, 300]);
    expect(nextLevelPrice(b, 0), 60);
    expect(nextLevelPrice(b, 1), 140);
    expect(nextLevelPrice(b, 2), 300);
    expect(nextLevelPrice(b, 3), isNull);
    expect(canUpgrade(b, 0, 60), isTrue);
    expect(canUpgrade(b, 0, 59), isFalse);
    expect(canUpgrade(b, 3, 9999), isFalse);
  });

  test('islandProgressPercent: 0% → 100% theo tổng cấp', () {
    const buildings = [
      IslandBuilding(id: 'a', name: 'A', desc: '', prices: [60, 140, 300]),
      IslandBuilding(id: 'b', name: 'B', desc: '', prices: [60, 140, 300]),
    ];
    expect(islandProgressPercent(buildings, const {}), 0);
    expect(islandProgressPercent(buildings, const {'a': 3, 'b': 3}), 100);
    expect(islandProgressPercent(buildings, const {'a': 3}), 50);
    expect(islandProgressPercent(buildings, const {'a': 1, 'b': 2}), 50);
    // Cấp vượt tối đa bị kẹp.
    expect(islandProgressPercent(buildings, const {'a': 9, 'b': 3}), 100);
    expect(islandProgressPercent(const [], const {}), 0);
  });
}
