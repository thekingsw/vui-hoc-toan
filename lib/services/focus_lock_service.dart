import 'package:flutter/services.dart';

/// Khóa cứng khi đang làm bài (cơ chế mới anh chốt 13/12/2026, bỏ
/// Trợ năng vì app ngân hàng chặn máy có dịch vụ Trợ năng): P hay
/// switch sang app máy tính để tính hộ, máy dùng chung nên không
/// dùng Device Owner, ghim màn hình thường thì bé bỏ ghim được.
/// Cách hiện tại: foreground service gác cổng (FocusLockService
/// phía native) quét app tiền cảnh bằng UsageStats; app lạ lên là
/// hiện màn che toàn màn hình + thử kéo app Toán về. Phụ huynh cấp
/// một lần 2 quyền trong Góc phụ huynh: vẽ trên ứng dụng khác +
/// truy cập dữ liệu sử dụng. Ngoài giờ làm bài không can thiệp gì.
/// Mọi lỗi native đều nuốt: khóa không được thì app vẫn chạy như cũ.
class FocusLockService {
  static const MethodChannel _channel =
      MethodChannel('vn.tinker.toan_lop_5/focus_lock');

  /// Vào chế độ làm bài. Trả về true nếu đã đủ 2 quyền (khóa cứng
  /// có tác dụng), false nếu phụ huynh chưa cấp.
  static Future<bool> enter() async {
    try {
      return await _channel.invokeMethod<bool>('enter') ?? false;
    } catch (_) {
      // Máy/test không có kênh native: coi như chưa sẵn sàng.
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

  /// Chẩn đoán khóa cứng cho Góc phụ huynh: trạng thái từng quyền,
  /// app tiền cảnh cuối, số lần hiện màn che. Lỗi kênh -> null.
  static Future<LockStatus?> lockStatus() async {
    try {
      final raw =
          await _channel.invokeMapMethod<String, dynamic>('lockStatus');
      if (raw == null) return null;
      return LockStatus.fromMap(raw);
    } catch (_) {
      return null;
    }
  }

  /// Mở đúng trang quyền "Vẽ trên ứng dụng khác" của app Toán.
  static Future<void> openOverlaySettings() async {
    try {
      await _channel.invokeMethod<void>('openOverlaySettings');
    } catch (_) {
      // Không mở được Cài đặt thì phụ huynh tự vào tay.
    }
  }

  /// Mở trang Cài đặt "Truy cập dữ liệu sử dụng".
  static Future<void> openUsageAccessSettings() async {
    try {
      await _channel.invokeMethod<void>('openUsageAccessSettings');
    } catch (_) {
      // Như trên.
    }
  }
}

/// Ảnh chụp trạng thái khóa cứng (native FocusLockState + 2 quyền).
class LockStatus {
  const LockStatus({
    required this.overlayPermission,
    required this.usageAccess,
    required this.active,
    required this.serviceRunning,
    required this.lastForegroundPkg,
    required this.overlayShown,
    required this.overlayCount,
    required this.overlayHideCount,
    required this.lastOverlayHiddenAtMs,
    required this.pullBackCount,
    this.lockLog = '',
  });

  factory LockStatus.fromMap(Map<String, dynamic> map) => LockStatus(
        overlayPermission: map['overlayPermission'] == true,
        usageAccess: map['usageAccess'] == true,
        active: map['active'] == true,
        serviceRunning: map['serviceRunning'] == true,
        lastForegroundPkg: (map['lastForegroundPkg'] as String?) ?? '',
        overlayShown: map['overlayShown'] == true,
        overlayCount: (map['overlayCount'] as num?)?.toInt() ?? 0,
        overlayHideCount: (map['overlayHideCount'] as num?)?.toInt() ?? 0,
        lastOverlayHiddenAtMs:
            (map['lastOverlayHiddenAtMs'] as num?)?.toInt() ?? 0,
        pullBackCount: (map['pullBackCount'] as num?)?.toInt() ?? 0,
        lockLog: (map['lockLog'] as String?) ?? '',
      );

  /// Quyền vẽ trên ứng dụng khác (màn che).
  final bool overlayPermission;

  /// Quyền truy cập dữ liệu sử dụng (biết app tiền cảnh).
  final bool usageAccess;

  /// Đủ cả 2 quyền: khóa cứng có tác dụng.
  bool get ready => overlayPermission && usageAccess;

  /// Đang trong màn làm bài (khóa đang kích hoạt).
  final bool active;

  /// Foreground service gác cổng đang chạy.
  final bool serviceRunning;

  final String lastForegroundPkg;

  /// Màn che toàn màn hình đang hiện.
  final bool overlayShown;

  /// Tổng số lần đã hiện màn che.
  final int overlayCount;

  /// Tổng số lần đã gỡ màn che.
  final int overlayHideCount;

  /// Thời điểm gỡ màn che gần nhất (epoch ms, 0 = chưa gỡ).
  final int lastOverlayHiddenAtMs;

  /// Tổng số lần thử kéo app về tự động.
  final int pullBackCount;

  /// Nhật ký chẩn đoán khóa: 40 sự kiện gần nhất (gói tiền cảnh
  /// đổi, hiện/gỡ màn che) kèm giờ, để biết gói nào chen vào
  /// khi màn che hiện sai (anh bảo bổ sung 25/12/2026).
  final String lockLog;
}
