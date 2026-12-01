// Logic thuần cho ảnh đại diện hồ sơ bé (Đợt 4 — avatar hồ sơ):
// định nghĩa avatar, avatar mặc định theo giới tính, chọn avatar
// đang dùng, màu viền riêng theo từng bé. Dữ liệu ở
// assets/config/avatars.json. Không chạm DB — test được độc lập.

import 'dart:convert';

import 'package:flutter/material.dart' show Color;
import 'package:flutter/services.dart' show rootBundle;

import 'profile_logic.dart';

/// Avatar mặc định của bé trai (cáo xanh, miễn phí).
const String avatarFoxBoyId = 'fox_boy';

/// Avatar mặc định của bé gái (cáo nơ hồng, miễn phí).
const String avatarFoxGirlId = 'fox_girl';

/// Một ảnh đại diện bé có thể chọn.
class AvatarDef {
  const AvatarDef({
    required this.id,
    required this.name,
    required this.price,
  });

  final String id;
  final String name;

  /// Giá xu (0 = miễn phí, luôn có sẵn để chọn).
  final int price;

  /// Ảnh avatar (đã tách nền).
  String get asset => 'assets/images/avatars/avatar_$id.webp';

  /// Id lưu trong owned_items khi đã mua.
  String get ownedId => 'avatar_$id';

  bool get isFree => price <= 0;
}

List<AvatarDef> parseAvatars(Map<String, dynamic> json) {
  final out = <AvatarDef>[];
  final raw = json['avatars'];
  if (raw is List) {
    for (final r in raw) {
      if (r is! Map) continue;
      out.add(AvatarDef(
        id: '${r['id'] ?? ''}',
        name: '${r['name'] ?? ''}',
        price: (r['price'] as num?)?.toInt() ?? 0,
      ));
    }
  }
  return out;
}

Future<List<AvatarDef>> loadAvatars() async {
  final text = await rootBundle.loadString('assets/config/avatars.json');
  return parseAvatars(jsonDecode(text) as Map<String, dynamic>);
}

/// Định nghĩa avatar theo id (null nếu không có trong danh mục).
AvatarDef? avatarById(List<AvatarDef> defs, String id) {
  for (final d in defs) {
    if (d.id == id) return d;
  }
  return null;
}

/// Avatar mặc định theo giới tính hồ sơ: bé gái cáo hồng,
/// còn lại (bé trai/lạ) cáo xanh.
String defaultAvatarIdForGender(String gender) =>
    gender == genderGirl ? avatarFoxGirlId : avatarFoxBoyId;

/// Bé đã có avatar này chưa: avatar miễn phí luôn có sẵn,
/// avatar mua phải nằm trong owned_items.
bool ownsAvatar(AvatarDef def, Set<String> ownedIds) =>
    def.isFree || ownedIds.contains(def.ownedId);

/// Avatar đang dùng của một hồ sơ:
/// - [chosenId] hợp lệ (có trong danh mục + đã sở hữu/miễn phí)
///   thì dùng đúng avatar đó;
/// - chưa chọn, chọn avatar lạ hoặc avatar chưa mua (vd vừa reset
///   tiến độ mất đồ) thì về avatar mặc định theo giới tính;
/// - danh mục trống (chưa nạp xong config) thì trả id mặc định.
String resolveAvatarId(
  List<AvatarDef> defs, {
  required String gender,
  String? chosenId,
  Set<String> ownedIds = const {},
}) {
  if (chosenId != null) {
    final chosen = avatarById(defs, chosenId);
    if (chosen != null && ownsAvatar(chosen, ownedIds)) return chosen.id;
  }
  final fallback = defaultAvatarIdForGender(gender);
  if (avatarById(defs, fallback) != null) return fallback;
  return defs.isEmpty ? fallback : defs.first.id;
}

/// Bảng màu viền avatar theo từng bé — 8 màu phân biệt rõ trên
/// nền trắng/nền biển.
const List<Color> profileColorPalette = [
  Color(0xFFEF6C00), // cam
  Color(0xFF1E88E5), // xanh dương
  Color(0xFF43A047), // xanh lá
  Color(0xFFD81B60), // hồng
  Color(0xFF8E24AA), // tím
  Color(0xFF00ACC1), // xanh ngọc
  Color(0xFFE53935), // đỏ
  Color(0xFFF9A825), // vàng đậm
];

/// Màu riêng của hồ sơ [profileId]: xác định theo id (cùng id
/// luôn cùng màu; id liên tiếp 1–8 ra 8 màu khác nhau, id 9 quay
/// lại màu của id 1).
Color profileColor(int profileId) {
  final n = profileColorPalette.length;
  return profileColorPalette[((profileId % n) + n) % n];
}
