import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/review_logic.dart';

void main() {
  group('groupSkillStats', () {
    test('gộp tag thô về 13 kỹ năng chuẩn và cộng dồn', () {
      final out = groupSkillStats(const [
        SkillStat(skill: 'so_sanh_so_thap_phan', correct: 10, wrong: 89),
        SkillStat(skill: 'lam_tron_so_thap_phan', correct: 16, wrong: 13),
        SkillStat(skill: 'so_thap_phan', correct: 5, wrong: 5),
        SkillStat(skill: 'dien-tich-hinh-tron', correct: 2, wrong: 2),
        SkillStat(skill: 'chu-vi-hinh-tron', correct: 2, wrong: 1),
        SkillStat(skill: 'doi_don_vi', correct: 4, wrong: 3),
        SkillStat(skill: 'bai-toan-loi-van', correct: 1, wrong: 0),
      ]);
      final byId = {for (final s in out) s.skill: s};
      expect(out.length, 4);
      expect(byId['so_thap_phan']!.correct, 31);
      expect(byId['so_thap_phan']!.wrong, 107);
      expect(byId['dien_tich_chu_vi']!.total, 7);
      expect(byId['doi_don_vi']!.total, 7);
      expect(byId['toan_loi_van']!.total, 1);
    });

    test('bỏ tag rác toàn số hoặc quá ngắn', () {
      final out = groupSkillStats(const [
        SkillStat(skill: '2', correct: 26, wrong: 14),
        SkillStat(skill: 'ab', correct: 1, wrong: 1),
        SkillStat(skill: 'so_tu_nhien', correct: 3, wrong: 1),
      ]);
      expect(out.map((s) => s.skill), ['so_tu_nhien']);
    });

    test('rỗng thì trả rỗng', () {
      expect(groupSkillStats(const []), isEmpty);
    });
  });
}
