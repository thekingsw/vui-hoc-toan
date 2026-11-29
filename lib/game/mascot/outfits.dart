import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import '../../providers/app_providers.dart' show MascotMood;
import 'emote_logic.dart';

/// Một trang phục (F8 mục 2): ảnh linh vật mặc sẵn theo từng dáng.
class Outfit {
  const Outfit({
    required this.id,
    required this.name,
    required this.parts,
    required this.price,
    required this.rarity,
    required this.emote,
  });

  final String id;
  final String name;

  /// Các món lẻ cũ cấu thành bộ (để giảm giá/tặng khi chuyển đổi).
  final List<String> parts;
  final int price;

  /// common | rare | epic.
  final String rarity;
  final Emote emote;

  /// Id lưu trong owned_items.
  String get ownedId => 'outfit_$id';

  String assetFor(MascotMood mood) {
    final key = switch (mood) {
      MascotMood.happy || MascotMood.excited => 'happy',
      MascotMood.neutral => 'neutral',
      MascotMood.sad => 'sad',
      MascotMood.think => 'think',
    };
    return 'assets/images/outfits/outfit_${id}_$key.webp';
  }
}

const noneOutfit = Outfit(
  id: 'none',
  name: 'Không mặc',
  parts: [],
  price: 0,
  rarity: 'common',
  emote: Emote.cheer,
);

List<Outfit> parseOutfits(Map<String, dynamic> json) {
  final out = <Outfit>[];
  final raw = json['outfits'];
  if (raw is List) {
    for (final r in raw) {
      if (r is! Map) continue;
      out.add(Outfit(
        id: '${r['id'] ?? ''}',
        name: '${r['name'] ?? ''}',
        parts: (r['parts'] as List? ?? []).map((e) => '$e').toList(),
        price: (r['price'] as num?)?.toInt() ?? 0,
        rarity: '${r['rarity'] ?? 'common'}',
        emote: switch ('${r['emote'] ?? 'cheer'}') {
          'cool' => Emote.cool,
          'spin' => Emote.spin,
          'dance' => Emote.dance,
          _ => Emote.cheer,
        },
      ));
    }
  }
  return out;
}

Future<List<Outfit>> loadOutfits() async {
  final text = await rootBundle.loadString('assets/config/outfits.json');
  return parseOutfits(jsonDecode(text) as Map<String, dynamic>);
}

/// Giá bộ sau khi giảm theo món lẻ bé đã sở hữu (F8 mục 2.4.6).
int outfitPriceFor(
    Outfit outfit, Set<String> ownedIds, Map<String, int> itemPrices) {
  var discount = 0;
  for (final part in outfit.parts) {
    if (ownedIds.contains(part)) discount += itemPrices[part] ?? 0;
  }
  final price = outfit.price - discount;
  return price < 0 ? 0 : price;
}

/// Các bộ bé đã sở hữu đủ mọi món → tặng luôn.
List<Outfit> giftedOutfits(List<Outfit> outfits, Set<String> ownedIds) {
  return outfits
      .where((o) =>
          o.parts.isNotEmpty &&
          o.parts.every(ownedIds.contains) &&
          !ownedIds.contains(o.ownedId))
      .toList();
}
