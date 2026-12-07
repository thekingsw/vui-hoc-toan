// Catalog đảo theo lớp (Đợt 4): lọc theo lớp, thứ tự riêng từng
// lớp, mở khóa đảo đầu mỗi lớp, ảnh + cảnh + vị trí bản đồ đủ cho
// mọi đảo trong catalog.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/data/island_catalog.dart';
import 'package:toan_lop_5/game/map/island_state.dart';
import 'package:toan_lop_5/game/map/map_layout.dart';
import 'package:toan_lop_5/game/scene/scene_config.dart';
import 'package:toan_lop_5/services/scoring.dart';

const grade5Ids = [
  'on_tap_bo_sung',
  'so_thap_phan',
  'don_vi_dien_tich',
  'phep_tinh_thap_phan',
  'hinh_phang',
  'on_tap_hk1',
  'ti_so',
  'the_tich',
  'hinh_khoi',
  'thoi_gian_van_toc',
  'thong_ke_xac_suat',
  'on_tap_cuoi_nam',
];

const grade3Ids = [
  'lop3_on_tap_bo_sung',
  'lop3_bang_nhan_chia',
  'lop3_hinh_phang_hinh_khoi',
  'lop3_nhan_chia_100',
  'lop3_don_vi_do',
  'lop3_nhan_chia_1000',
  'lop3_on_tap_hk1',
  'lop3_so_den_10000',
  'lop3_chu_vi_dien_tich',
  'lop3_phep_tinh_10000',
  'lop3_so_den_100000',
  'lop3_cong_tru_100000',
  'lop3_dong_ho_tien',
  'lop3_nhan_chia_100000',
  'lop3_thong_ke_xac_suat',
  'lop3_on_tap_cuoi_nam',
];

void main() {
  group('catalogForGrade', () {
    test('lớp 5 giữ nguyên 12 đảo cũ đúng thứ tự', () {
      final catalog = catalogForGrade(5);
      expect(catalog.map((m) => m.id).toList(), grade5Ids);
      expect(catalog.every((m) => m.grade == 5), isTrue);
      expect(catalog.map((m) => m.order).toList(),
          [for (var i = 1; i <= 12; i++) i]);
    });

    test('lớp 3 có đủ 16 đảo theo SPEC, thứ tự 1–16 riêng của lớp', () {
      final catalog = catalogForGrade(3);
      expect(catalog.map((m) => m.id).toList(), grade3Ids);
      expect(catalog.every((m) => m.grade == 3), isTrue);
      expect(catalog.map((m) => m.order).toList(),
          [for (var i = 1; i <= 16; i++) i]);
      expect(catalog.every((m) => m.title.isNotEmpty), isTrue);
      expect(catalog.every((m) => m.subtitle.isNotEmpty), isTrue);
    });

    test('lớp chưa có danh mục trả rỗng', () {
      expect(catalogForGrade(4), isEmpty);
      expect(catalogForGrade(0), isEmpty);
      expect(catalogForGrade(99), isEmpty);
      expect(islandOrderIdsForGrade(4), isEmpty);
    });

    test('id không trùng trong toàn catalog, islandOrderIds là lớp 5', () {
      final ids = islandCatalog.map((m) => m.id).toList();
      expect(ids.toSet().length, ids.length);
      expect(islandOrderIds, grade5Ids);
      expect(islandOrderIdsForGrade(3), grade3Ids);
    });
  });

  group('mở khóa theo thứ tự trong lớp', () {
    test('đảo đầu tiên của mỗi lớp luôn mở', () {
      expect(isIslandUnlocked(0, {}, {}, islandOrderIdsForGrade(5)), isTrue);
      expect(isIslandUnlocked(0, {}, {}, islandOrderIdsForGrade(3)), isTrue);
    });

    test('đảo lớp 3 mở khi đảo trước trong lớp đạt ≥1 sao', () {
      final order = islandOrderIdsForGrade(3);
      expect(isIslandUnlocked(1, {}, {}, order), isFalse);
      expect(isIslandUnlocked(1, {order[0]: 1}, {}, order), isTrue);
      expect(isIslandUnlocked(2, {order[0]: 3}, {}, order), isFalse);
      expect(isIslandUnlocked(2, {order[1]: 2}, {}, order), isTrue);
    });

    test('sao của lớp khác không mở đảo lớp này; phụ huynh mở tay được', () {
      final order = islandOrderIdsForGrade(3);
      // Sao ở đảo lớp 5 không tính cho đảo lớp 3.
      expect(isIslandUnlocked(1, {'on_tap_bo_sung': 3}, {}, order), isFalse);
      expect(isIslandUnlocked(5, {}, {order[5]}, order), isTrue);
    });

    test('đảo hiện tại của hồ sơ lớp 3 là đảo đầu khi mới có dữ liệu', () {
      final order = islandOrderIdsForGrade(3);
      final states = <String, IslandDisplayState>{
        for (var i = 0; i < order.length; i++)
          order[i]: islandDisplayState(
            hasData: i == 0,
            unlocked: isIslandUnlocked(i, {}, {}, order),
            bestStars: 0,
          ),
      };
      expect(states[order[0]], IslandDisplayState.current);
      expect(states[order[1]], IslandDisplayState.mystery);
      expect(currentIslandId(order, states), order[0]);
    });
  });

  group('tài nguyên theo catalog', () {
    test('mọi đảo có ảnh đảo + bản .b64', () {
      for (final meta in islandCatalog) {
        final path = 'assets/images/islands/${meta.id}.webp';
        expect(File(path).existsSync(), isTrue, reason: path);
        expect(File('$path.b64').existsSync(), isTrue, reason: '$path.b64');
      }
    });

    test('mọi đảo có cấu hình cảnh parse được, boss hợp lệ', () {
      for (final meta in islandCatalog) {
        final path = 'assets/config/island_scenes/${meta.id}.json';
        expect(File(path).existsSync(), isTrue, reason: path);
        final cfg = parseSceneConfig(
            jsonDecode(File(path).readAsStringSync())
                as Map<String, dynamic>);
        expect(['crab', 'octopus', 'ghostship'], contains(cfg.bossSprite),
            reason: path);
        expect(cfg.bossName.isNotEmpty, isTrue, reason: path);
        expect(File(cfg.background).existsSync(), isTrue,
            reason: '$path -> ${cfg.background}');
        // Nodes: đảo có dữ liệu thật thì điền đủ theo bài (đảo 3.1
        // từ đầu, thêm 4 đảo lớp 3 từ 1.27.7), đảo chưa có dữ liệu
        // thì để trống để màn đảo tự xếp zig-zag. Kiểm tra cấu
        // trúc mọi node thay vì bắt trống: lessonId có, icon tồn
        // tại, tọa độ trong [0,1], không trùng bài.
        final seenLessons = <String>{};
        for (final n in cfg.nodes) {
          expect(n.lessonId.isNotEmpty, isTrue, reason: path);
          expect(seenLessons.add(n.lessonId), isTrue,
              reason: '$path trùng bài ${n.lessonId}');
          expect(n.x, inInclusiveRange(0.0, 1.0), reason: path);
          expect(n.y, inInclusiveRange(0.0, 1.0), reason: path);
          expect(File('assets/images/nodes/${n.icon}.webp').existsSync(),
              isTrue,
              reason: '$path -> icon ${n.icon}');
        }
      }
    });

    test('đảo 3.1 đủ 7 nodes theo thứ tự bài, icon tồn tại', () {
      final cfg = parseSceneConfig(jsonDecode(
              File('assets/config/island_scenes/lop3_on_tap_bo_sung.json')
                  .readAsStringSync())
          as Map<String, dynamic>);
      expect(cfg.background,
          'assets/images/scenes/lop3_on_tap_bo_sung_bg.webp');
      expect(cfg.nodes.map((n) => n.lessonId).toList(), [
        'lop3_on_tap_so_den_1000',
        'lop3_on_tap_cong_tru_1000',
        'lop3_tim_thanh_phan_cong_tru',
        'lop3_on_tap_bang_nhan_2_5',
        'lop3_bang_nhan_3',
        'lop3_bang_nhan_4',
        'lop3_on_tap_hinh_hoc_do_luong',
      ]);
      // Bài boss không nằm trong nodes (dùng trường boss riêng).
      expect(cfg.nodeFor('lop3_boss_chu_de_1'), isNull);
      String? prevIcon;
      for (final n in cfg.nodes) {
        expect(File('assets/images/nodes/${n.icon}.webp').existsSync(),
            isTrue,
            reason: n.icon);
        expect(n.icon, isNot(prevIcon), reason: 'icon trùng liên tiếp');
        prevIcon = n.icon;
        expect(n.x, inInclusiveRange(0, 1), reason: n.lessonId);
        expect(n.y, inInclusiveRange(0, 1), reason: n.lessonId);
      }
      // Bài 1 ở dưới cùng, các bài sau lên dần về phía boss.
      for (var i = 1; i < cfg.nodes.length; i++) {
        expect(cfg.nodes[i].y, lessThan(cfg.nodes[i - 1].y),
            reason: cfg.nodes[i].lessonId);
      }
    });

    test('boss lớp 3 xoay 3 sprite + hue theo index như lớp 5', () {
      final sprites = ['crab', 'octopus', 'ghostship'];
      for (var i = 0; i < grade3Ids.length; i++) {
        final cfg = parseSceneConfig(jsonDecode(
                File('assets/config/island_scenes/${grade3Ids[i]}.json')
                    .readAsStringSync())
            as Map<String, dynamic>);
        expect(cfg.bossSprite, sprites[i % 3], reason: grade3Ids[i]);
        expect(cfg.bossHue, i * 40.0, reason: grade3Ids[i]);
      }
    });

    test('bản đồ có vị trí cho mọi đảo trong catalog', () {
      final layout = parseMapLayout(
          jsonDecode(File('assets/config/map_layout.json').readAsStringSync())
              as Map<String, dynamic>);
      for (final meta in islandCatalog) {
        expect(layout.spotFor(meta.id), isNotNull, reason: meta.id);
      }
      // y của mỗi lớp chạy 0..n-1 riêng theo lớp.
      for (final grade in [3, 5]) {
        final ys = catalogForGrade(grade)
            .map((m) => layout.spotFor(m.id)!.y)
            .toList()
          ..sort();
        expect(ys, [for (var i = 0; i < ys.length; i++) i.toDouble()],
            reason: 'lớp $grade');
      }
    });
  });
}
