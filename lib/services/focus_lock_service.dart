import 'package:flutter/services.dart';

/// Khóa cứng khi đang làm bài (anh chốt 13/12/2026): P hay switch
/// sang app máy tính để tính hộ, máy dùng chung nên không dùng
/// Device Owner, ghim màn hình thường thì bé bỏ ghim được. Cách
/// hiện tại: "người gác cổng" Trợ năng (FocusGuardService phía
/// native) — phụ huynh bật một lần trong Cài đặt; vào Luyện tập /
/// Thi thử / Thử thách là màn hình sáng liên tục và app khác lên
/// tiền cảnh sẽ bị kéo về app Toán ngay. Ngoài giờ làm bài không
/// can thiệp gì. Mọi lỗi native đều nuốt: khóa không được thì app
/// vẫn chạy như cũ.
class FocusLockService {
  static const MethodChannel _channel =
      MethodChannel('vn.tinker.toan_lop_5/focus_lock');

  /// Vào chế độ làm bài. Trả về true nếu gác cổng Trợ năng đã được
  /// phụ huynh bật (khóa cứng có tác dụng), false nếu chưa bật.
  static Future<bool> enter() async {
    try {
      return await _channel.invokeMethod<bool>('enter') ?? false;
    } catch (_) {
      // Máy/test không có kênh native: coi như chưa bật.
      return false;
    }
  }

  static Future<void> exit() async {
    try {
      await _channel.invokeMethod<void>('exit');
    } catch (_) {
      // Như trên.
    }
  }

  /// Gác cổng Trợ năng đã bật trong Cài đặt chưa (Góc phụ huynh
  /// hiện trạng thái + nhắc phụ huynh bật).
  static Future<bool> isGuardEnabled() async {
    try {
      return await _channel.invokeMethod<bool>('isGuardEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod<void>('openAccessibilitySettings');
    } catch (_) {
      // Không mở được Cài đặt thì phụ huynh tự vào tay.
    }
  }
}
