// Test logic thuần bạn đồng hành (F7 mục 7C.5) + parse file dữ liệu.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/map/companion_logic.dart';

void main() {
  test('parseCompanions: đọc đúng file assets/config/companions.json', () {
    final text = File('assets/config/companions.json').readAsStringSync();
    final companions =
        parseCompanions(jsonDecode(text) as Map<String, dynamic>);
    expect(companions.length, 4);
    expect(companions.map((c) => c.id),
        ['dolphin', 'turtle', 'seagull', 'reindeer']);
    for (final c in companions) {
      expect(c.prices, [90, 200, 400], reason: c.id);
      expect(c.maxLevel, 3);
      expect(c.name, isNotEmpty);
      expect(c.asset, 'assets/images/companions/companion_${c.id}.webp');
      // Ảnh phải có thật trên đĩa (kèm bản .b64 cho CI) — trừ bạn
      // event (Noel) đang chờ art, đi qua gói asset v4.
      if (c.event == null) {
        expect(File(c.asset).existsSync(), isTrue, reason: c.asset);
        expect(File('${c.asset}.b64').existsSync(), isTrue, reason: c.asset);
      }
    }
    expect(companions[0].kind, CompanionKind.swim);
    expect(companions[1].kind, CompanionKind.swim);
    expect(companions[2].kind, CompanionKind.fly);
    expect(companions[3].kind, CompanionKind.fly);
    expect(companions[3].event, 'noel');
    // Hướng mặt gốc trong ảnh: cá heo phải, rùa + hải âu trái.
    expect(companions[0].facesRight, isTrue);
    expect(companions[1].facesRight, isFalse);
    expect(companions[2].facesRight, isFalse);
    expect(companions[3].facesRight, isFalse);
    // Ảnh theo cấp: đủ 3 ảnh/bạn, có thật trên đĩa kèm .b64.
    // Tuần lộc dùng tên riêng (cấp 1 là bản sao noel_reindeer).
    expect(companions[3].images, [
      'companion_reindeer.webp',
      'reindeer_bell.webp',
      'reindeer_wreath.webp',
    ]);
    final pendingArt = <String>{};
    for (final c in companions) {
      if (c.event != null) {
        for (final img in c.images) {
          pendingArt.add('assets/images/companions/$img');
          pendingArt.add('assets/images/companions/$img.b64');
        }
        pendingArt.add(c.asset);
        pendingArt.add('${c.asset}.b64');
        continue;
      }
      expect(c.images, [
        'companion_${c.id}.webp',
        'companion_${c.id}_lv2.webp',
        'companion_${c.id}_lv3.webp',
      ], reason: c.id);
      for (final img in c.images) {
        final path = 'assets/images/companions/$img';
        expect(File(path).existsSync(), isTrue, reason: path);
        expect(File('$path.b64').existsSync(), isTrue, reason: path);
      }
    }
    expect(pendingArt, {
      'assets/images/companions/companion_reindeer.webp',
      'assets/images/companions/companion_reindeer.webp.b64',
      'assets/images/companions/reindeer_bell.webp',
      'assets/images/companions/reindeer_bell.webp.b64',
      'assets/images/companions/reindeer_wreath.webp',
      'assets/images/companions/reindeer_wreath.webp.b64',
    });
  });

  test('assetForLevel: cấp 0–1 ảnh gốc, cấp 2 lv2, cấp 3+ lv3', () {
    const c = Companion(
        id: 'dolphin',
        name: 'Cá heo',
        desc: '',
        kind: CompanionKind.swim,
        prices: [90, 200, 400],
        images: [
          'companion_dolphin.webp',
          'companion_dolphin_lv2.webp',
          'companion_dolphin_lv3.webp',
        ]);
    const base = 'assets/images/companions/';
    expect(c.assetForLevel(0), '${base}companion_dolphin.webp');
    expect(c.assetForLevel(1), '${base}companion_dolphin.webp');
    expect(c.assetForLevel(2), '${base}companion_dolphin_lv2.webp');
    expect(c.assetForLevel(3), '${base}companion_dolphin_lv3.webp');
    expect(c.assetForLevel(9), '${base}companion_dolphin_lv3.webp');
    // Thiếu danh sách ảnh → về ảnh gốc theo quy ước tên.
    const noImages = Companion(
        id: 'turtle',
        name: 'Rùa biển',
        desc: '',
        kind: CompanionKind.swim,
        prices: [90, 200, 400]);
    expect(noImages.assetForLevel(3), noImages.asset);
    // Danh sách ảnh ngắn hơn số cấp → kẹp ở ảnh cuối.
    const oneImage = Companion(
        id: 'seagull',
        name: 'Hải âu',
        desc: '',
        kind: CompanionKind.fly,
        prices: [90, 200, 400],
        images: ['companion_seagull.webp']);
    expect(oneImage.assetForLevel(3),
        '${base}companion_seagull.webp');
  });

  test('nextCompanionPrice/canUpgradeCompanion theo cấp và xu', () {
    const c = Companion(
        id: 'dolphin',
        name: 'Cá heo',
        desc: '',
        kind: CompanionKind.swim,
        prices: [90, 200, 400]);
    expect(nextCompanionPrice(c, 0), 90);
    expect(nextCompanionPrice(c, 1), 200);
    expect(nextCompanionPrice(c, 2), 400);
    expect(nextCompanionPrice(c, 3), isNull);
    expect(nextCompanionPrice(c, -1), isNull);
    expect(canUpgradeCompanion(c, 0, 90), isTrue);
    expect(canUpgradeCompanion(c, 0, 89), isFalse);
    expect(canUpgradeCompanion(c, 3, 9999), isFalse);
  });

  test('cấp 2 biết nhảy, cấp 3 biết hát', () {
    expect(companionCanJump(0), isFalse);
    expect(companionCanJump(1), isFalse);
    expect(companionCanJump(2), isTrue);
    expect(companionCanJump(3), isTrue);
    expect(companionCanSing(2), isFalse);
    expect(companionCanSing(3), isTrue);
  });

  test('companionBob: nhấp nhô bị chặn biên, khác nhau bơi/bay', () {
    for (var t = 0.0; t < 30; t += 0.13) {
      expect(companionBob(t, CompanionKind.swim).abs(), lessThanOrEqualTo(3));
      expect(companionBob(t, CompanionKind.fly).abs(), lessThanOrEqualTo(5));
    }
    expect(companionBob(0, CompanionKind.swim), 0);
    // Hai loại không trùng pha hoàn toàn.
    expect(companionBob(0.6, CompanionKind.swim),
        isNot(companionBob(0.6, CompanionKind.fly)));
  });

  test('companionJumpHeight: 0 ngoài cú nhảy, vọt trong 0,9 s mỗi 7 s', () {
    expect(companionJumpHeight(0), 0);
    expect(companionJumpHeight(0.45), closeTo(1, 0.001));
    expect(companionJumpHeight(0.9), 0);
    expect(companionJumpHeight(3.5), 0);
    expect(companionJumpHeight(7 + 0.45), closeTo(1, 0.001));
    expect(companionJumpHeight(14 + 0.45), closeTo(1, 0.001));
    for (var t = 0.0; t < 30; t += 0.07) {
      final h = companionJumpHeight(t);
      expect(h, inInclusiveRange(0, 1));
    }
  });

  test('companionSingTime: hát 2,7 s mỗi 9 s, ngoài đoạn trả null', () {
    expect(companionSingTime(0), 0);
    expect(companionSingTime(1.5), 1.5);
    expect(companionSingTime(2.7), isNull);
    expect(companionSingTime(5), isNull);
    expect(companionSingTime(9 + 1.0), 1.0);
    expect(companionSingTime(18 + 2.0), 2.0);
  });

  test('companionFaceRight: chỉ quay phải khi thuyền chạy sang phải', () {
    expect(companionFaceRight(100, 200), isTrue);
    expect(companionFaceRight(200, 100), isFalse);
    expect(companionFaceRight(100, 100), isFalse);
  });
}
