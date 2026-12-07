// Cầu nối Dart → Android để đổi icon app theo event (1.27.13).
//
// Gọi qua MethodChannel "vn.tinker.toan_lop_5/app_icon" (xem
// MainActivity.setEventIcon): bật bí danh launcher Noel khi event
// mở, tắt khi hết event. Chỉ gọi native khi trạng thái đổi so với
// lần áp dụng trước để tránh gọi thừa mỗi lần màn hình build lại.
// Lỗi kênh (vd máy cũ chưa có code native) thì bỏ qua im lặng.
import 'package:flutter/services.dart';

import '../game/minigame/event_logic.dart';
import 'app_icon_logic.dart';

class AppIconService {
  AppIconService._();

  static const _channel =
      MethodChannel('vn.tinker.toan_lop_5/app_icon');

  static bool? _lastApplied;

  /// Áp dụng icon theo theme event hiện tại (gọi khi theme đổi).
  static Future<void> applyEventIcon(EventTheme theme) async {
    final eventActive = useNoelIcon(theme);
    if (_lastApplied == eventActive) return;
    _lastApplied = eventActive;
    try {
      await _channel.invokeMethod<void>(
          'setEventIcon', {'eventActive': eventActive});
    } catch (_) {
      // Kênh chưa có / gọi lỗi: giữ icon hiện tại, thử lại lần sau.
      _lastApplied = null;
    }
  }

  /// Chỉ dùng trong test: đặt lại trạng thái đã áp dụng.
  static void debugReset() => _lastApplied = null;
}
