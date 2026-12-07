// Logic thuần chọn icon app theo event (1.27.13).
//
// Icon Noel chỉ bật khi theme event có hậu tố nền cảnh mùa đông
// (sceneSuffix, vd `_winter`): đúng đợt Noel đang mở trên Soạn bài.
// Event khác không có sceneSuffix (hoặc hết event) thì icon thường.
import '../game/minigame/event_logic.dart';

/// True = dùng icon Noel (bí danh launcher MainActivityNoel),
/// false = icon thường (MainActivity).
bool useNoelIcon(EventTheme theme) =>
    theme.sceneSuffix != null && theme.sceneSuffix!.isNotEmpty;
