// Logic thuần cho bạn đồng hành (F7 mục 7C.5): cá heo, rùa biển,
// hải âu đi theo thuyền trên bản đồ. Mỗi bạn 3 cấp — cấp 2 biết
// nhảy, cấp 3 biết hát. Tuyệt đối không có đói/buồn/chết: chỉ có
// phần thưởng khi nâng cấp. Dữ liệu ở assets/config/companions.json.
// Không chạm DB/UI — test được độc lập.

import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart' show rootBundle;

/// Bạn đồng hành bơi dưới nước hay bay trên trời.
enum CompanionKind { swim, fly }

/// Một bạn đồng hành.
class Companion {
  const Companion({
    required this.id,
    required this.name,
    required this.desc,
    required this.kind,
    required this.prices,
    this.facesRight = false,
    this.images = const [],
    this.event,
  });

  final String id;
  final String name;
  final String desc;
  final CompanionKind kind;

  /// Ảnh gốc quay mặt sang phải hay trái (cá heo phải, rùa + hải
  /// âu trái) — để lật đúng chiều khi thuyền đổi hướng.
  final bool facesRight;

  /// Giá từng cấp (cấp 1, 2, 3).
  final List<int> prices;

  /// Tên file ảnh theo cấp (cấp 1, 2, 3) trong
  /// assets/images/companions/. Cấp cao ngoại hình đẹp hơn
  /// (cấp 2 thêm phụ kiện, cấp 3 vương miện + lấp lánh).
  final List<String> images;

  /// Event bán bạn này (vd 'noel'); null = bán quanh năm.
  final String? event;

  int get maxLevel => prices.length;

  /// Ảnh của bạn (đã tách nền).
  String get asset => 'assets/images/companions/companion_$id.webp';

  /// Ảnh theo cấp: cấp 0–1 dùng ảnh gốc, cấp 2 dùng ảnh lv2,
  /// cấp 3 trở lên dùng ảnh lv3. Thiếu danh sách ảnh thì về
  /// ảnh gốc.
  String assetForLevel(int level) {
    if (images.isEmpty) return asset;
    final idx = (level - 1).clamp(0, images.length - 1);
    return 'assets/images/companions/${images[idx]}';
  }
}

/// Chuẩn hóa trường `event` đọc từ JSON: chỉ giữ chuỗi không
/// rỗng, còn lại → null = bán quanh năm.
String? _eventOrNull(Object? value) {
  if (value is! String) return null;
  final v = value.trim();
  return v.isEmpty ? null : v;
}

List<Companion> parseCompanions(Map<String, dynamic> json) {
  final out = <Companion>[];
  final raw = json['companions'];
  if (raw is List) {
    for (final r in raw) {
      if (r is! Map) continue;
      out.add(Companion(
        id: '${r['id'] ?? ''}',
        name: '${r['name'] ?? ''}',
        desc: '${r['desc'] ?? ''}',
        kind: r['kind'] == 'fly' ? CompanionKind.fly : CompanionKind.swim,
        facesRight: r['faces_right'] == true,
        prices: (r['prices'] as List? ?? [])
            .map((e) => (e as num).toInt())
            .toList(),
        images: (r['images'] as List? ?? []).map((e) => '$e').toList(),
        event: _eventOrNull(r['event']),
      ));
    }
  }
  return out;
}

Future<List<Companion>> loadCompanions() async {
  final text = await rootBundle.loadString('assets/config/companions.json');
  return parseCompanions(jsonDecode(text) as Map<String, dynamic>);
}

/// Giá để lên cấp kế tiếp của bạn đang ở [level] (0 = chưa có bạn).
/// Trả null khi đã cấp tối đa.
int? nextCompanionPrice(Companion companion, int level) {
  if (level < 0 || level >= companion.prices.length) return null;
  return companion.prices[level];
}

/// Có mua/nâng cấp được không (chưa tối đa + đủ xu).
bool canUpgradeCompanion(Companion companion, int level, int coins) {
  final price = nextCompanionPrice(companion, level);
  return price != null && coins >= price;
}

/// Cấp 2 trở lên biết nhảy; cấp 3 biết hát (F7 mục 7C.5).
bool companionCanJump(int level) => level >= 2;
bool companionCanSing(int level) => level >= 3;

// --- Chuyển động (hàm thuần theo thời gian t tính bằng giây) ---

/// Nhấp nhô theo sóng: lệch dọc (dp) quanh vị trí nghỉ.
/// Bạn bơi nhấp nhô ±3 dp chu kỳ 2,4 s (cùng nhịp thuyền);
/// bạn bay lượn ±5 dp chu kỳ 3,2 s.
double companionBob(double t, CompanionKind kind) {
  return switch (kind) {
    CompanionKind.swim => 3 * math.sin(2 * math.pi * t / 2.4),
    CompanionKind.fly => 5 * math.sin(2 * math.pi * t / 3.2 + 1.0),
  };
}

/// Chu kỳ nhảy: mỗi 7 giây nhảy một lần, cú nhảy kéo dài 0,9 s.
const double companionJumpPeriod = 7.0;
const double companionJumpDuration = 0.9;

/// Chiều cao cú nhảy tại thời gian [t]: 0 hầu hết thời gian,
/// vọt lên theo hình sin trong 0,9 s đầu mỗi chu kỳ 7 s.
/// Trả về tỉ lệ 0..1 (nhân với chiều cao nhảy mong muốn).
double companionJumpHeight(double t) {
  final phase = t % companionJumpPeriod;
  if (phase >= companionJumpDuration) return 0;
  return math.sin(math.pi * phase / companionJumpDuration);
}

/// Chu kỳ hát: mỗi 9 giây hát một đoạn 2,7 s (3 nốt nhạc).
const double companionSingPeriod = 9.0;
const double companionSingDuration = 2.7;

/// Thời gian trong đoạn hát hiện tại tại [t] (giây), hoặc null
/// nếu lúc này bạn không hát. Dùng cho MusicNotes (t tính từ 0).
double? companionSingTime(double t) {
  final phase = t % companionSingPeriod;
  if (phase >= companionSingDuration) return null;
  return phase;
}

/// Bạn có quay mặt sang phải không. Thuyền chạy sang phải
/// ([toX] > [fromX]) thì bạn quay phải theo; đứng yên hoặc chạy
/// trái thì quay trái. Sprite tự lật ảnh theo hướng gốc của bạn.
bool companionFaceRight(double fromX, double toX) => toX > fromX;
