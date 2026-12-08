import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../providers/app_providers.dart' show MascotMood;
import '../shop/shop_items.dart';

/// Điểm gắn phụ kiện (mũ/kính/khăn...) lên linh vật theo từng
/// dáng — dữ liệu ở assets/config/mascot_anchors.json, x/y là tỉ
/// lệ 0..1 của ảnh vuông linh vật. Trước 2.0.6 dữ liệu này có sẵn
/// nhưng không nơi nào vẽ phụ kiện nên mua mũ xong cáo không đội.
class MascotAnchors {
  const MascotAnchors(this._byMood) : _tilt = const {};

  /// moodKey → mount → điểm neo.
  final Map<String, Map<String, Offset>> _byMood;
  final Map<String, double> _tilt;

  MascotAnchors._(this._byMood, this._tilt);

  Offset? anchorFor(String moodKey, String mount) =>
      _byMood[moodKey]?[mount] ?? _byMood['happy']?[mount];

  /// Độ nghiêng đầu (độ) áp cho đồ gắn ở hat/eyes.
  double tiltFor(String moodKey) => _tilt[moodKey] ?? 0;
}

/// Khóa dáng trong mascot_anchors.json, khớp assetFor của trang phục.
String anchorMoodKey(MascotMood mood) => switch (mood) {
      MascotMood.happy || MascotMood.excited => 'happy',
      MascotMood.neutral => 'neutral',
      MascotMood.sad => 'sad',
      MascotMood.think => 'think',
    };

MascotAnchors parseMascotAnchors(Map<String, dynamic> json) {
  final byMood = <String, Map<String, Offset>>{};
  final tilt = <String, double>{};
  for (final entry in json.entries) {
    final v = entry.value;
    if (v is! Map) continue;
    final mounts = <String, Offset>{};
    for (final m in v.entries) {
      final p = m.value;
      if (p is Map) {
        mounts['${m.key}'] = Offset(
          (p['x'] as num?)?.toDouble() ?? 0.5,
          (p['y'] as num?)?.toDouble() ?? 0.5,
        );
      } else if (m.key == 'tilt' && p is num) {
        tilt[entry.key] = p.toDouble();
      }
    }
    byMood[entry.key] = mounts;
  }
  return MascotAnchors._(byMood, tilt);
}

/// Điểm neo dự phòng lúc file cấu hình chưa nạp xong (dáng happy
/// trong mascot_anchors.json) để mũ không nhảy vị trí khi nạp xong.
const fallbackMascotAnchors = MascotAnchors({
  'happy': {
    'hat': Offset(0.43, 0.25),
    'eyes': Offset(0.43, 0.345),
    'neck': Offset(0.43, 0.545),
    'shoulder': Offset(0.24, 0.56),
  },
});

final mascotAnchorsProvider = FutureProvider<MascotAnchors>((ref) async {
  final text =
      await rootBundle.loadString('assets/config/mascot_anchors.json');
  return parseMascotAnchors(jsonDecode(text) as Map<String, dynamic>);
});

/// Khung vẽ một phụ kiện trên khung ảnh vuông linh vật cạnh
/// [canvas]: bề rộng món = fitScale × canvas, điểm pivot của món
/// khớp đúng điểm neo của dáng. Trả null khi món không có fit
/// hoặc không có điểm neo cho mount đó.
Rect? accessoryRect({
  required double canvas,
  required ShopItem item,
  required MascotAnchors anchors,
  required MascotMood mood,
}) {
  final mount = item.fitMount;
  final scale = item.fitScale;
  if (mount == null || scale == null) return null;
  final anchor = anchors.anchorFor(anchorMoodKey(mood), mount);
  if (anchor == null) return null;
  final w = scale * canvas;
  return Rect.fromLTWH(
    anchor.dx * canvas - item.fitPivotX * w,
    anchor.dy * canvas - item.fitPivotY * w,
    w,
    w,
  );
}

/// Góc xoay (radian) cho phụ kiện gắn ở hat/eyes theo độ nghiêng
/// đầu của dáng; mount khác không xoay.
double accessoryTiltRad(ShopItem item, MascotAnchors anchors, MascotMood mood) {
  if (item.fitMount != 'hat' && item.fitMount != 'eyes') return 0;
  return anchors.tiltFor(anchorMoodKey(mood)) * math.pi / 180;
}

/// Thứ tự vẽ phụ kiện: áo choàng (body) sau lưng cáo, rồi khăn,
/// thú cưng trên vai, kính, mũ trên cùng.
int accessoryDrawOrder(ShopItem item) => switch (item.slot) {
      'body' => 0,
      'neck' => 1,
      'pet' => 2,
      'eyes' => 3,
      'hat' => 4,
      _ => 1,
    };
