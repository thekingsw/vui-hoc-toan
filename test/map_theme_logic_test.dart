// Test logic thuần chủ đề bản đồ (F7 mục 7C.4) + parse file dữ liệu.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/map/map_theme_logic.dart';
import 'package:toan_lop_5/game/map/map_theme_painter.dart';
import 'package:toan_lop_5/theme/game_theme.dart';

void main() {
  test('parseMapThemes: đọc đúng file assets/config/map_themes.json', () {
    final text = File('assets/config/map_themes.json').readAsStringSync();
    final themes = parseMapThemes(jsonDecode(text) as Map<String, dynamic>);
    expect(themes.length, 4);
    expect(themes.map((t) => t.id), ['day', 'sunset', 'night', 'noel_night']);
    expect(themes[0].price, 0);
    expect(themes[0].isDefault, isTrue);
    expect(themes[1].price, 150);
    expect(themes[2].price, 250);
    expect(themes[3].price, 250);
    expect(themes[3].event, 'noel');
    for (final t in themes) {
      expect(t.name, isNotEmpty);
    }
  });

  test('resolveMapTheme: null/id lạ → ban ngày', () {
    const themes = [
      MapTheme(id: 'day', name: 'Ban ngày', desc: '', price: 0),
      MapTheme(id: 'sunset', name: 'Hoàng hôn', desc: '', price: 150),
      MapTheme(id: 'night', name: 'Đêm sao', desc: '', price: 250),
    ];
    expect(resolveMapTheme(themes, null).id, 'day');
    expect(resolveMapTheme(themes, 'sunset').id, 'sunset');
    expect(resolveMapTheme(themes, 'night').id, 'night');
    expect(resolveMapTheme(themes, 'khong_ton_tai').id, 'day');
    expect(resolveMapTheme(const [], 'night').id, 'day');
  });

  test('ownsMapTheme: mặc định luôn có, chủ đề khác cần mua', () {
    const day = MapTheme(id: 'day', name: '', desc: '', price: 0);
    const sunset = MapTheme(id: 'sunset', name: '', desc: '', price: 150);
    expect(ownsMapTheme(day, const {}), isTrue);
    expect(ownsMapTheme(sunset, const {}), isFalse);
    expect(ownsMapTheme(sunset, const {'theme_sunset'}), isTrue);
    expect(themeOwnedId('night'), 'theme_night');
  });

  test('seaGradientFor: mỗi chủ đề một cặp màu, ban ngày là màu biển gốc',
      () {
    expect(seaGradientFor('day'), [GameColors.seaDeep, GameColors.seaLight]);
    expect(seaGradientFor('sunset'), isNot(seaGradientFor('day')));
    expect(seaGradientFor('night'), isNot(seaGradientFor('day')));
    expect(seaGradientFor('sunset'), isNot(seaGradientFor('night')));
    // Đêm Noel vẽ bằng code: gradient riêng, khác cả đêm sao.
    expect(seaGradientFor('noel_night'), isNot(seaGradientFor('day')));
    expect(seaGradientFor('noel_night'), isNot(seaGradientFor('night')));
    // Id lạ rơi về ban ngày.
    expect(seaGradientFor('la'), seaGradientFor('day'));
  });
}
