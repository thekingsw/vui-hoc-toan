import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/minigame/event_logic.dart';

const _noelJson = {
  'enabled': true,
  'id': 'noel_2026',
  'name': 'Châu rơi Noel',
  'start_date': '2026-12-05',
  'end_date': '2026-12-26',
  'theme': {
    'music': 'assets/sounds/music_jingle_bells.ogg',
    'snowfall': true,
    'fishing_bg': 'assets/images/scenes/noel_fishing_bg.webp',
    'cannon_bg': 'assets/images/scenes/noel_cannon_bg.webp',
    'card_decor': 'assets/images/minigame/noel_card_decor.webp',
    'card_border_color': '#C62828',
    'reindeer': 'assets/images/minigame/noel_reindeer.webp',
  },
};

void main() {
  group('parseEventConfig', () {
    test('đọc đủ season + theme Noel', () {
      final c = parseEventConfig(_noelJson);
      expect(c, isNotNull);
      expect(c!.season.id, 'noel_2026');
      expect(c.theme.music, 'assets/sounds/music_jingle_bells.ogg');
      expect(c.theme.snowfall, isTrue);
      expect(c.theme.fishingBg, 'assets/images/scenes/noel_fishing_bg.webp');
      expect(c.theme.cannonBg, 'assets/images/scenes/noel_cannon_bg.webp');
      expect(c.theme.cardDecor, 'assets/images/minigame/noel_card_decor.webp');
      expect(c.theme.cardBorderColor, 0xFFC62828);
      expect(c.theme.reindeer, 'assets/images/minigame/noel_reindeer.webp');
      expect(c.theme.isEmpty, isFalse);
    });

    test('theme thiếu reindeer → null (không bay), tương thích ngược', () {
      final t = parseEventTheme({'snowfall': true});
      expect(t.reindeer, isNull);
      expect(t.snowfall, isTrue);
      expect(parseEventTheme({'reindeer': ''}).reindeer, isNull);
      expect(parseEventTheme({'reindeer': 42}).reindeer, isNull);
    });

    test('season cũ không có theme → theme rỗng, vẫn đọc được', () {
      final c = parseEventConfig({
        'enabled': true,
        'id': 'cu',
        'name': 'Cũ',
        'start_date': '2026-12-05',
        'end_date': '2026-12-26',
      });
      expect(c, isNotNull);
      expect(c!.theme.isEmpty, isTrue);
    });

    test('theme sai kiểu → rỗng từng trường, không ném lỗi', () {
      final t = parseEventTheme({
        'music': 123,
        'snowfall': 'co',
        'fishing_bg': '',
        'card_border_color': 'khong-phai-mau',
      });
      expect(t.music, isNull);
      expect(t.snowfall, isFalse);
      expect(t.fishingBg, isNull);
      expect(t.cardBorderColor, isNull);
    });

    test('màu dạng số và dạng 8 chữ số', () {
      expect(parseEventTheme({'card_border_color': 0xFF112233}).cardBorderColor,
          0xFF112233);
      expect(
          parseEventTheme({'card_border_color': 'FF112233'}).cardBorderColor,
          0xFF112233);
    });

    test('json không phải map → null', () {
      expect(parseEventConfig(null), isNull);
      expect(parseEventConfig('x'), isNull);
    });
  });

  group('eventIsOpen / activeEventTheme', () {
    final c = parseEventConfig(_noelJson);

    test('trong khoảng ngày → mở + theme áp dụng', () {
      expect(eventIsOpen(c, '2026-12-05'), isTrue);
      expect(eventIsOpen(c, '2026-12-26'), isTrue);
      expect(activeEventTheme(c, '2026-12-10').snowfall, isTrue);
    });

    test('ngoài khoảng ngày → đóng + theme rỗng (giao diện thường)', () {
      expect(eventIsOpen(c, '2026-12-04'), isFalse);
      expect(eventIsOpen(c, '2026-12-27'), isFalse);
      expect(activeEventTheme(c, '2026-12-27').isEmpty, isTrue);
    });

    test('tắt enabled → đóng', () {
      final off = parseEventConfig({..._noelJson, 'enabled': false});
      expect(eventIsOpen(off, '2026-12-10'), isFalse);
    });
  });

  group('chọn nền + nhạc theo event', () {
    final theme = parseEventConfig(_noelJson)!.theme;

    test('nền câu cá / đại bác theo event', () {
      expect(eventBackgroundFor(theme, fishing: true),
          'assets/images/scenes/noel_fishing_bg.webp');
      expect(eventBackgroundFor(theme, fishing: false),
          'assets/images/scenes/noel_cannon_bg.webp');
    });

    test('theme rỗng → null (dùng nền/nhạc thường)', () {
      const empty = EventTheme();
      expect(eventBackgroundFor(empty, fishing: true), isNull);
      expect(eventBackgroundFor(empty, fishing: false), isNull);
      expect(eventMusicFor(empty), isNull);
    });

    test('nhạc event', () {
      expect(eventMusicFor(theme), 'assets/sounds/music_jingle_bells.ogg');
    });
  });

  group('scene_suffix / eventSceneBackground', () {
    test('parse scene_suffix; thiếu/rỗng/sai kiểu → null', () {
      expect(parseEventTheme({'scene_suffix': '_winter'}).sceneSuffix,
          '_winter');
      expect(parseEventTheme({'scene_suffix': ''}).sceneSuffix, isNull);
      expect(parseEventTheme({'scene_suffix': 42}).sceneSuffix, isNull);
      expect(parseEventTheme({}).sceneSuffix, isNull);
    });

    test('có hậu tố: chèn trước .webp của nền _bg.webp', () {
      const theme = EventTheme(sceneSuffix: '_winter');
      expect(
        eventSceneBackground(
            'assets/images/scenes/lop3_on_tap_bo_sung_bg.webp', theme),
        'assets/images/scenes/lop3_on_tap_bo_sung_bg_winter.webp',
      );
      expect(theme.isEmpty, isFalse);
    });

    test('không hậu tố → nguyên đường dẫn thường', () {
      const empty = EventTheme();
      expect(
        eventSceneBackground('assets/images/scenes/hinh_phang_bg.webp', empty),
        'assets/images/scenes/hinh_phang_bg.webp',
      );
    });

    test('đường dẫn lạ (không kết thúc _bg.webp) → nguyên đường dẫn', () {
      const theme = EventTheme(sceneSuffix: '_winter');
      expect(eventSceneBackground('assets/images/scenes/la.webp', theme),
          'assets/images/scenes/la.webp');
      expect(eventSceneBackground('', theme), '');
    });
  });
}
