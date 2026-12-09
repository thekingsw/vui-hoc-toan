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
    this.gender = outfitGenderAll,
    this.event,
  });

  final String id;
  final String name;

  /// Các món lẻ cũ cấu thành bộ (để giảm giá/tặng khi chuyển đổi).
  final List<String> parts;
  final int price;

  /// common | rare | epic.
  final String rarity;
  final Emote emote;

  /// Giới tính hợp với bộ (Đợt 4 bước 3): 'all' (bé nào cũng thấy),
  /// 'girl' (chỉ hồ sơ bé gái) hoặc 'boy' (chỉ hồ sơ bé trai).
  final String gender;

  /// Event bán bộ này (vd 'noel'); null = bán quanh năm.
  final String? event;

  /// Id lưu trong owned_items.
  String get ownedId => 'outfit_$id';

  /// Bộ nguyên con (art riêng, không cấu thành từ món lẻ):
  /// mặc vào là cởi hết phụ kiện (mũ/kính/khăn/áo choàng/thú
  /// cưng) — không vẽ chồng lên bộ, cả xem trước lẫn đã trang
  /// bị. Phụ kiện vẫn giữ trạng thái trang bị trong DB, đổi lại
  /// bộ thường (có parts) hoặc không mặc thì hiện lại như cũ.
  /// Anh chốt 08/12/2026 khi chuyển Mũ tuần lộc thành bộ
  /// Cáo tuần lộc: đồ riêng lẻ chồng lên bộ nguyên con xấu,
  /// không ăn nhập.
  bool get isFullBody => id != 'none' && parts.isEmpty;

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
  gender: outfitGenderAll,
);

/// Giá trị trường `gender` của trang phục (Đợt 4 bước 3).
const String outfitGenderAll = 'all';
const String outfitGenderBoy = 'boy';
const String outfitGenderGirl = 'girl';

/// Chuẩn hóa `gender` đọc từ JSON: chỉ 'boy'/'girl' giữ nguyên,
/// còn lại (thiếu/lạ) → 'all' để không bộ nào bị ẩn oan.
String normalizeOutfitGender(String? gender) => switch (gender) {
      outfitGenderBoy => outfitGenderBoy,
      outfitGenderGirl => outfitGenderGirl,
      _ => outfitGenderAll,
    };

/// Bộ [o] có hợp với giới tính hồ sơ [gender] ('boy'/'girl') không.
bool outfitVisibleForGender(Outfit o, String gender) =>
    o.gender == outfitGenderAll || o.gender == gender;

/// Các bộ hồ sơ giới tính [gender] được thấy ở cửa hàng/Chợ đảo:
/// bộ chung ('all') + bộ đúng giới tính. Giới tính lạ → chỉ bộ chung.
List<Outfit> outfitsForGender(List<Outfit> outfits, String gender) =>
    outfits.where((o) => outfitVisibleForGender(o, gender)).toList();

/// Chuẩn hóa trường `event` đọc từ JSON: chỉ giữ chuỗi không
/// rỗng, còn lại → null = bán quanh năm.
String? _eventOrNull(Object? value) {
  if (value is! String) return null;
  final v = value.trim();
  return v.isEmpty ? null : v;
}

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
        gender: normalizeOutfitGender(r['gender']?.toString()),
        event: _eventOrNull(r['event']),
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
