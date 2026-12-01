// Avatar hồ sơ (Đợt 4 — avatar hồ sơ): mặc định theo giới tính,
// chọn avatar đang dùng, màu viền riêng theo từng bé.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/avatar_logic.dart';
import 'package:toan_lop_5/services/profile_logic.dart';

void main() {
  const defs = [
    AvatarDef(id: 'fox_boy', name: 'Cáo xanh', price: 0),
    AvatarDef(id: 'fox_girl', name: 'Cáo hồng', price: 0),
    AvatarDef(id: 'rabbit', name: 'Thỏ', price: 120),
    AvatarDef(id: 'panda', name: 'Gấu trúc', price: 200),
  ];

  group('defaultAvatarIdForGender', () {
    test('bé trai → cáo xanh, bé gái → cáo hồng', () {
      expect(defaultAvatarIdForGender(genderBoy), 'fox_boy');
      expect(defaultAvatarIdForGender(genderGirl), 'fox_girl');
    });

    test('giới tính lạ → cáo xanh', () {
      expect(defaultAvatarIdForGender(''), 'fox_boy');
      expect(defaultAvatarIdForGender('xyz'), 'fox_boy');
    });
  });

  group('ownsAvatar', () {
    test('avatar miễn phí luôn có sẵn', () {
      expect(ownsAvatar(defs[0], {}), isTrue);
      expect(ownsAvatar(defs[1], {}), isTrue);
    });

    test('avatar mua phải nằm trong owned_items', () {
      expect(ownsAvatar(defs[3], {}), isFalse);
      expect(ownsAvatar(defs[3], {'avatar_panda'}), isTrue);
      expect(ownsAvatar(defs[3], {'avatar_rabbit'}), isFalse);
    });
  });

  group('resolveAvatarId', () {
    test('chưa chọn → mặc định theo giới tính', () {
      expect(resolveAvatarId(defs, gender: genderBoy), 'fox_boy');
      expect(resolveAvatarId(defs, gender: genderGirl), 'fox_girl');
    });

    test('đã chọn avatar đã mua → dùng avatar đó', () {
      expect(
        resolveAvatarId(defs,
            gender: genderGirl,
            chosenId: 'panda',
            ownedIds: {'avatar_panda'}),
        'panda',
      );
    });

    test('chọn avatar chưa mua → về mặc định theo giới tính', () {
      expect(
        resolveAvatarId(defs, gender: genderGirl, chosenId: 'panda'),
        'fox_girl',
      );
      expect(
        resolveAvatarId(defs, gender: genderBoy, chosenId: 'rabbit'),
        'fox_boy',
      );
    });

    test('chọn avatar miễn phí khác giới tính vẫn dùng được', () {
      expect(
        resolveAvatarId(defs, gender: genderBoy, chosenId: 'fox_girl'),
        'fox_girl',
      );
    });

    test('chọn id lạ → về mặc định', () {
      expect(
        resolveAvatarId(defs, gender: genderBoy, chosenId: 'khong_co'),
        'fox_boy',
      );
    });

    test('danh mục trống → id mặc định theo giới tính', () {
      expect(resolveAvatarId(const [], gender: genderGirl), 'fox_girl');
      expect(resolveAvatarId(const [], gender: genderBoy), 'fox_boy');
    });
  });

  group('profileColor', () {
    test('cùng id luôn cùng màu', () {
      expect(profileColor(1), profileColor(1));
      expect(profileColor(7), profileColor(7));
    });

    test('id 1–8 ra 8 màu khác nhau theo bảng', () {
      final colors = {for (var i = 1; i <= 8; i++) profileColor(i)};
      expect(colors, hasLength(8));
      expect(profileColor(1), profileColorPalette[1]);
      expect(profileColor(8), profileColorPalette[0]);
    });

    test('id 9 quay lại màu của id 1; id 0/âm không lỗi', () {
      expect(profileColor(9), profileColor(1));
      expect(profileColor(0), profileColorPalette[0]);
      expect(profileColor(-1), profileColorPalette[7]);
    });
  });

  test('file avatars.json thật: 8 avatar, 2 mặc định miễn phí, '
      '6 avatar mua giá 100–300, đủ ảnh + .b64', () {
    final json = jsonDecode(
            File('assets/config/avatars.json').readAsStringSync())
        as Map<String, dynamic>;
    final parsed = parseAvatars(json);
    expect(parsed, hasLength(8));

    final byId = {for (final d in parsed) d.id: d};
    expect(byId['fox_boy']?.price, 0);
    expect(byId['fox_girl']?.price, 0);
    final purchasable = parsed.where((d) => !d.isFree).toList();
    expect(purchasable, hasLength(6));
    for (final d in purchasable) {
      expect(d.price, inInclusiveRange(100, 300), reason: d.id);
    }
    for (final d in parsed) {
      expect(File(d.asset).existsSync(), isTrue, reason: d.asset);
      expect(File('${d.asset}.b64').existsSync(), isTrue,
          reason: '${d.asset}.b64');
      expect(d.ownedId, 'avatar_${d.id}');
    }
  });
}
