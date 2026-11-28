import 'package:flutter/services.dart';

/// Sự kiện có phản hồi rung.
enum HapticEvent {
  tap,
  correct,
  wrong,
  combo,
  star,
  chest,
}

/// Mức rung cho từng sự kiện (null = không rung).
/// Sai dùng medium, không bao giờ heavy — không làm bé giật mình.
enum HapticLevel { selection, light, medium, heavy }

/// Hàm thuần quyết định rung: chỉ rung khi phụ huynh bật rung và
/// không bật giảm hiệu ứng.
HapticLevel? hapticFor(
  HapticEvent event, {
  required bool hapticsEnabled,
  required bool reduceEffects,
}) {
  if (!hapticsEnabled || reduceEffects) return null;
  return switch (event) {
    HapticEvent.tap => HapticLevel.selection,
    HapticEvent.correct => HapticLevel.light,
    HapticEvent.wrong => HapticLevel.medium,
    HapticEvent.combo => HapticLevel.medium,
    HapticEvent.star => HapticLevel.light,
    HapticEvent.chest => HapticLevel.heavy,
  };
}

/// Bọc kênh rung native (MainActivity gọi Vibrator trực tiếp).
/// Không dùng HapticFeedback vì bị cài đặt "rung chạm" của máy
/// chi phối — nhiều máy để 0 nên không rung chút nào.
class HapticService {
  bool enabled = true;
  bool reduceEffects = false;

  static const _channel = MethodChannel('vn.tinker.toan_lop_5/haptics');

  // (thời lượng ms, biên độ 1–255) theo mức rung.
  static const _params = {
    HapticLevel.selection: (12, 70),
    HapticLevel.light: (25, 130),
    HapticLevel.medium: (45, 190),
    HapticLevel.heavy: (70, 255),
  };

  void fire(HapticEvent event) {
    final level = hapticFor(
      event,
      hapticsEnabled: enabled,
      reduceEffects: reduceEffects,
    );
    if (level == null) return;
    final (ms, amp) = _params[level]!;
    _channel
        .invokeMethod('vibrate', {'durationMs': ms, 'amplitude': amp})
        .catchError((_) => null);
  }
}
