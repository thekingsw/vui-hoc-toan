import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/skill_logic.dart';

void main() {
  group('prettySkillName', () {
    test('13 mã chuẩn ra tiếng Việt có dấu khớp skills.json', () {
      expect(prettySkillName('so_tu_nhien'), 'Số tự nhiên');
      expect(prettySkillName('phan_so'), 'Phân số');
      expect(prettySkillName('so_thap_phan'), 'Số thập phân');
      expect(prettySkillName('cong_tru_thap_phan'), 'Cộng trừ số thập phân');
      expect(prettySkillName('nhan_chia_thap_phan'), 'Nhân chia số thập phân');
      expect(prettySkillName('doi_don_vi'), 'Đổi đơn vị đo');
      expect(prettySkillName('dien_tich_chu_vi'), 'Diện tích và chu vi');
      expect(prettySkillName('hinh_hoc'), 'Hình học');
      expect(prettySkillName('toan_loi_van'), 'Toán có lời văn');
      expect(prettySkillName('ti_so'), 'Tỉ số và phần trăm');
      expect(prettySkillName('the_tich'), 'Thể tích');
      expect(prettySkillName('thoi_gian_van_toc'), 'Thời gian và vận tốc');
      expect(prettySkillName('thong_ke'), 'Thống kê');
    });

    test('mã lạ ngoài 13 mã: fallback bỏ gạch dưới + viết hoa chữ đầu', () {
      expect(prettySkillName('ky_nang_la'), 'Ky nang la');
      expect(prettySkillName('abc'), 'Abc');
    });

    test('chuỗi rỗng trả nguyên', () {
      expect(prettySkillName(''), '');
    });
  });
}
