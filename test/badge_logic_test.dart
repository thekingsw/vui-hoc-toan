import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/badge_logic.dart';
import 'package:toan_lop_5/services/skill_logic.dart';

void main() {
  group('unseenBadgeIds', () {
    test('chỉ lấy huy hiệu seen = 0', () {
      final rows = <Map<String, Object?>>[
        {'badge_id': 'saver:1', 'seen': 0},
        {'badge_id': 'builder:1', 'seen': 1},
        {'badge_id': 'skill:so_tu_nhien:1', 'seen': 0},
      ];
      expect(unseenBadgeIds(rows), {'saver:1', 'skill:so_tu_nhien:1'});
    });

    test('thiếu cột seen coi như chưa xem', () {
      final rows = <Map<String, Object?>>[
        {'badge_id': 'saver:1'},
      ];
      expect(unseenBadgeIds(rows), {'saver:1'});
    });

    test('rỗng khi mọi huy hiệu đã xem', () {
      final rows = <Map<String, Object?>>[
        {'badge_id': 'saver:1', 'seen': 1},
      ];
      expect(unseenBadgeIds(rows), isEmpty);
    });
  });

  group('normalizeTag', () {
    test('bỏ dấu, gạch ngang/dưới về một dạng', () {
      expect(normalizeTag('đổi đơn vị diện tích'), 'doi_don_vi_dien_tich');
      expect(normalizeTag('dien-tich-hinh-tam-giac'), 'dien_tich_hinh_tam_giac');
      expect(normalizeTag('km² sang ha'), 'km2_sang_ha');
      expect(normalizeTag('TRU_SO_THAP_PHAN'), 'tru_so_thap_phan');
    });
  });

  group('skillForTag', () {
    test('gộp các tag thật vào kỹ năng chuẩn', () {
      expect(skillForTag('cong_phan_so'), 'phan_so');
      expect(skillForTag('quy_dong_mau_so'), 'phan_so');
      expect(skillForTag('doi_hon_so_thanh_phan_so'), 'phan_so');
      expect(skillForTag('phan_so_thap_phan'), 'so_thap_phan');
      expect(skillForTag('so-sanh-so-thap-phan'), 'so_thap_phan');
      expect(skillForTag('lam-tron-so-thap-phan'), 'so_thap_phan');
      expect(skillForTag('tru_so_thap_phan'), 'cong_tru_thap_phan');
      expect(skillForTag('cộng số thập phân'), 'cong_tru_thap_phan');
      expect(skillForTag('nhan-so-thap-phan'), 'nhan_chia_thap_phan');
      expect(skillForTag('nhan_chia_10_100_1000'), 'nhan_chia_thap_phan');
      expect(skillForTag('đổi đơn vị diện tích'), 'doi_don_vi');
      expect(skillForTag('ha'), 'doi_don_vi');
      expect(skillForTag('dien-tich-hinh-tam-giac'), 'dien_tich_chu_vi');
      expect(skillForTag('chu-vi-hinh-tron'), 'dien_tich_chu_vi');
      expect(skillForTag('ban-kinh-duong-kinh'), 'hinh_hoc');
      expect(skillForTag('hinh-thang'), 'hinh_hoc');
      expect(skillForTag('bai-toan-loi-van'), 'toan_loi_van');
      expect(skillForTag('giai_toan_hai_buoc'), 'toan_loi_van');
      expect(skillForTag('on_tap_so_tu_nhien'), 'so_tu_nhien');
      expect(skillForTag('gia_tri_chu_so'), 'so_tu_nhien');
      expect(skillForTag('ti_so_phan_tram'), 'ti_so');
      expect(skillForTag('the_tich_hop_chu_nhat'), 'the_tich');
      expect(skillForTag('van_toc'), 'thoi_gian_van_toc');
      expect(skillForTag('bieu_do_hinh_quat'), 'thong_ke');
    });

    test('tag lạ giữ nguyên dạng chuẩn hóa', () {
      expect(skillForTag('xyz-abc'), 'xyz_abc');
    });
  });

  group('evaluateSkillTier', () {
    List<bool> w(int correct, int total) =>
        [...List.filled(correct, true), ...List.filled(total - correct, false)];

    test('chưa đủ 10 câu thì chưa có bậc', () {
      expect(evaluateSkillTier(w(9, 9), 3), 0);
      expect(evaluateSkillTier(const [], 0), 0);
    });

    test('Đồng: ≥10 câu, đúng ≥70% (sát biên)', () {
      expect(evaluateSkillTier(w(7, 10), 1), 1);
      expect(evaluateSkillTier(w(6, 10), 1), 0);
      expect(evaluateSkillTier(w(14, 19), 1), 1); // 73,7% nhưng chưa đủ 20
    });

    test('Bạc: đủ 20 câu, ≥80% (sát biên)', () {
      expect(evaluateSkillTier(w(16, 20), 1), 2);
      expect(evaluateSkillTier(w(15, 20), 1), 1);
    });

    test('Vàng: đủ 20, ≥90% và trải ≥2 ngày', () {
      expect(evaluateSkillTier(w(18, 20), 2), 3);
      expect(evaluateSkillTier(w(18, 20), 1), 2); // 1 ngày → chỉ Bạc
      expect(evaluateSkillTier(w(17, 20), 5), 2);
    });
  });

  group('detectComeback', () {
    AnswerEvent e(String q, bool ok, String d) => AnswerEvent(q, ok, d);

    test('sai ngày trước, đúng hôm nay = 1 lần', () {
      expect(
        detectComeback([
          e('q1', false, '2026-11-28'),
          e('q1', true, '2026-11-29'),
        ]),
        1,
      );
    });

    test('sai và đúng cùng ngày không tính', () {
      expect(
        detectComeback([
          e('q1', false, '2026-11-29'),
          e('q1', true, '2026-11-29'),
        ]),
        0,
      );
    });

    test('mỗi câu tối đa 1 lần mỗi ngày, qua ngày khác tính tiếp', () {
      expect(
        detectComeback([
          e('q1', false, '2026-11-27'),
          e('q1', true, '2026-11-28'),
          e('q1', true, '2026-11-28'),
          e('q1', true, '2026-11-29'),
          e('q2', true, '2026-11-29'),
        ]),
        2,
      );
    });
  });

  group('reachedMilestones', () {
    test('trả các mốc đã chạm', () {
      expect(reachedMilestones(25, [5, 25, 100]), [5, 25]);
      expect(reachedMilestones(4, [5, 25, 100]), isEmpty);
    });
  });
}
