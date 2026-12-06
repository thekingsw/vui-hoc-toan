import 'noel_logic.dart';

/// Logic thuần cho event theo mùa (phase event): cấu hình event mở
/// rộng từ season.json — thêm trường `theme` (nhạc nền, tuyết rơi,
/// nền mini game thường, trang trí thẻ Hôm nay). Season cũ không có
/// theme vẫn đọc được (theme rỗng). Không đụng Flutter/DB.

/// Giao diện theo event. Mọi trường đều tùy chọn; rỗng = giao diện
/// thường. Đường dẫn là asset path trong gói asset tải về.
class EventTheme {
  const EventTheme({
    this.music,
    this.snowfall = false,
    this.fishingBg,
    this.cannonBg,
    this.cardDecor,
    this.cardBorderColor,
    this.reindeer,
    this.sceneSuffix,
  });

  /// Tên file nhạc nền event trong gói asset, vd
  /// `assets/sounds/music_jingle_bells.ogg`; null = nhạc thường.
  final String? music;

  /// Hiệu ứng tuyết rơi trên bản đồ + Sân chơi.
  final bool snowfall;

  /// Nền Câu cá số theo event; null = nền thường.
  final String? fishingBg;

  /// Nền Đại bác theo event; null = nền thường.
  final String? cannonBg;

  /// Ảnh trang trí góc thẻ «Hôm nay học»; null = không trang trí.
  final String? cardDecor;

  /// Màu viền thẻ «Hôm nay học» dạng ARGB (vd 0xFFC62828); null =
  /// màu viền thường.
  final int? cardBorderColor;

  /// Ảnh xe tuần lộc bay qua bản đồ theo chu kỳ; null = không bay.
  final String? reindeer;

  /// Hậu tố nền cảnh đảo theo event (vd `_winter`): nền thường
  /// `..._bg.webp` → nền event `..._bg_winter.webp`. Null/rỗng =
  /// nền thường.
  final String? sceneSuffix;

  bool get isEmpty =>
      music == null &&
      !snowfall &&
      fishingBg == null &&
      cannonBg == null &&
      cardDecor == null &&
      cardBorderColor == null &&
      reindeer == null &&
      sceneSuffix == null;
}

/// Cấu hình event = season + theme giao diện.
class EventConfig {
  const EventConfig({required this.season, required this.theme});

  final SeasonConfig season;
  final EventTheme theme;
}

String? _strOrNull(dynamic v) {
  if (v is String && v.trim().isNotEmpty) return v.trim();
  return null;
}

int? _colorOrNull(dynamic v) {
  if (v is num) return v.toInt();
  if (v is String) {
    final s = v.trim().replaceFirst('#', '');
    if (s.isEmpty) return null;
    final n = int.tryParse(s, radix: 16);
    if (n == null) return null;
    // 6 chữ số RRGGBB → thêm alpha FF.
    return s.length <= 6 ? (0xFF000000 | n) : n;
  }
  return null;
}

/// Đọc theme từ JSON đã giải mã (trường `theme` của season.json).
/// Thiếu/sai kiểu → theme rỗng, không ném lỗi.
EventTheme parseEventTheme(dynamic json) {
  if (json is! Map) return const EventTheme();
  final m = Map<String, dynamic>.from(json);
  final snowRaw = m['snowfall'];
  return EventTheme(
    music: _strOrNull(m['music']),
    snowfall: snowRaw == true || snowRaw == 1,
    fishingBg: _strOrNull(m['fishing_bg']),
    cannonBg: _strOrNull(m['cannon_bg']),
    cardDecor: _strOrNull(m['card_decor']),
    cardBorderColor: _colorOrNull(m['card_border_color']),
    reindeer: _strOrNull(m['reindeer']),
    sceneSuffix: _strOrNull(m['scene_suffix']),
  );
}

/// Đọc cấu hình event từ season.json đã giải mã (gồm cả trường theme
/// nếu có). Season cũ không có theme → theme rỗng. Null nếu season
/// không đọc được.
EventConfig? parseEventConfig(dynamic json) {
  final season = parseSeasonConfig(json);
  if (season == null) return null;
  final theme = json is Map ? parseEventTheme(json['theme']) : const EventTheme();
  return EventConfig(season: season, theme: theme);
}

/// Event có đang mở vào ngày [today] không (dùng lại luật season).
bool eventIsOpen(EventConfig? config, String today) =>
    seasonIsOpen(config?.season, today);

/// Theme đang áp dụng: event mở thì dùng theme của event, đóng thì
/// theme rỗng (giao diện thường).
EventTheme activeEventTheme(EventConfig? config, String today) {
  if (!eventIsOpen(config, today)) return const EventTheme();
  return config!.theme;
}

/// Chọn nền mini game: event mở + có nền event thì dùng nền event,
/// còn lại null (màn tự dùng nền thường).
String? eventBackgroundFor(EventTheme theme, {required bool fishing}) =>
    fishing ? theme.fishingBg : theme.cannonBg;

/// Chọn nhạc nền: event mở + có nhạc event thì trả đường dẫn nhạc
/// event trong gói asset, còn lại null (nhạc thường trong APK).
String? eventMusicFor(EventTheme theme) => theme.music;

/// Đường dẫn nền cảnh đảo theo event: theme có [EventTheme.sceneSuffix]
/// và đường dẫn thường kết thúc bằng `_bg.webp` thì chèn hậu tố
/// trước `.webp` (`..._bg.webp` → `..._bg_winter.webp`). Không có
/// hậu tố hoặc đường dẫn lạ → trả nguyên đường dẫn thường.
String eventSceneBackground(String backgroundPath, EventTheme theme) {
  final suffix = theme.sceneSuffix;
  if (suffix == null || suffix.isEmpty) return backgroundPath;
  const tail = '_bg.webp';
  if (!backgroundPath.endsWith(tail)) return backgroundPath;
  return '${backgroundPath.substring(0, backgroundPath.length - '.webp'.length)}$suffix.webp';
}
