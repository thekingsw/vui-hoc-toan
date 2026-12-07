// Logic thuần cho item shop theo event (phase event Noel):
// item event chỉ bán khi event mở, món đã mua giữ vĩnh viễn.
// Không đụng Flutter/DB để unit test được.

import '../game/minigame/event_logic.dart';

/// Id event trong trường `event` của catalog shop.
const String noelEventId = 'noel';

/// Event Noel có đang mở không: theme event có hậu tố nền mùa
/// đông (sceneSuffix, vd `_winter`). Event đóng/hết hạn thì theme
/// rỗng nên hậu tố null — khớp luật icon app 1.27.13.
bool noelEventActive(EventTheme theme) =>
    theme.sceneSuffix != null && theme.sceneSuffix!.isNotEmpty;

/// Item có hiện trong gian hàng không: item thường (event null)
/// luôn hiện; item event chỉ hiện khi event mở — trừ khi bé đã
/// mua thì giữ vĩnh viễn, hiện cả sau khi event đóng.
bool eventShopItemVisible(String? event,
    {required bool eventActive, required bool owned}) {
  if (event == null || event.isEmpty) return true;
  return eventActive || owned;
}

/// Ngày kết thúc season dạng yyyy-MM-dd → '26/12' cho banner.
/// Sai/thiếu định dạng → '' (banner dùng câu dự phòng).
String formatEventEndShort(String endDate) {
  final parts = endDate.split('-');
  if (parts.length != 3) return '';
  final year = int.tryParse(parts[0]);
  final month = int.tryParse(parts[1]);
  final day = int.tryParse(parts[2]);
  if (year == null || month == null || day == null) return '';
  if (month < 1 || month > 12 || day < 1 || day > 31) return '';
  return '$day/$month';
}
