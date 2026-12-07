// Logic thuần chọn icon app theo event (1.27.13):
// theme có sceneSuffix (vd `_winter` của Noel) → icon Noel,
// theme rỗng / event khác không có sceneSuffix → icon thường.
import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/minigame/event_logic.dart';
import 'package:toan_lop_5/services/app_icon_logic.dart';

void main() {
  test('theme Noel (sceneSuffix _winter) → icon Noel', () {
    expect(
        useNoelIcon(const EventTheme(sceneSuffix: '_winter')), isTrue);
  });

  test('theme rỗng (hết event) → icon thường', () {
    expect(useNoelIcon(const EventTheme()), isFalse);
  });

  test('theme event không có sceneSuffix → icon thường', () {
    expect(
        useNoelIcon(const EventTheme(
            music: 'music_jingle_bells.ogg', snowfall: true)),
        isFalse);
  });
}
