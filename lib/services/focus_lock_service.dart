import 'package:flutter/services.dart';

/// Khóa tập trung khi đang làm bài (anh chốt 13/12/2026): P hay
/// switch sang app máy tính để tính hộ. Vào Luyện tập / Thi thử /
/// Thử thách là:
/// - màn hình sáng liên tục (FLAG_KEEP_SCREEN_ON phía native),
/// - ghim màn hình Android (startLockTask): Home / đa nhiệm không
///   ra được, làm xong bài mới gỡ.
/// Android cố ý chừa đường thoát giữ Back + đa nhiệm; phụ huynh
/// thoát giữa chừng bằng PIN góc phụ huynh (FocusLockGuard).
/// Mọi lỗi native đều nuốt: khóa không được thì app vẫn chạy như cũ.
class FocusLockService {
  static const MethodChannel _channel =
      MethodChannel('vn.tinker.toan_lop_5/focus_lock');

  static Future<void> enter() async {
    try {
      await _channel.invokeMethod<void>('enter');
    } catch (_) {
      // Máy/test không có kênh native: bỏ qua.
    }
  }

  static Future<void> exit() async {
    try {
      await _channel.invokeMethod<void>('exit');
    } catch (_) {
      // Như trên.
    }
  }
}
