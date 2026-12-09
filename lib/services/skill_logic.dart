// Chuẩn hóa tag câu hỏi thành kỹ năng chuẩn (SPEC F4).
// Tag trong dữ liệu không nhất quán (có dấu/không dấu, gạch ngang/
// gạch dưới) nên phải chuẩn hóa rồi gộp theo từ khóa.

/// Bỏ dấu tiếng Việt, thường hóa, [- ] → _.
String normalizeTag(String tag) {
  const groups = <String, String>{
    'a': 'àáâãạảấầẩẫậắằẳẵặă',
    'e': 'èéêẹẻẽếềểễệ',
    'i': 'ìíỉị',
    'o': 'òóôõọỏốồổỗộơớờởỡợ',
    'u': 'ùúụủứừửữựư',
    'y': 'ýỳỵỷỹ',
    'd': 'đ',
  };
  final buf = StringBuffer();
  for (final ch in tag.trim().toLowerCase().split('')) {
    var done = false;
    for (final e in groups.entries) {
      if (e.value.contains(ch)) {
        buf.write(e.key);
        done = true;
        break;
      }
    }
    if (done) continue;
    if (ch == '-' || ch == ' ') {
      buf.write('_');
    } else if (ch == '²') {
      buf.write('2');
    } else if (ch == '³') {
      buf.write('3');
    } else {
      buf.write(ch);
    }
  }
  return buf.toString().replaceAll(RegExp(r'_+'), '_');
}

/// Tag đã chuẩn hóa → skill_id. Thứ tự kiểm tra quan trọng:
/// trường hợp cụ thể trước, tổng quát sau.
String skillForTag(String rawTag) {
  final t = normalizeTag(rawTag);
  bool has(String s) => t.contains(s);

  if (has('phan_so_thap_phan') || has('viet_so_do_dang_so_thap_phan')) {
    return 'so_thap_phan';
  }
  if (has('phan_so') || has('hon_so') || has('quy_dong') || has('rut_gon') ||
      has('tu_so_mau_so') || has('cung_mau_so')) {
    return 'phan_so';
  }
  if (has('thap_phan')) {
    if (has('cong') || has('tru')) return 'cong_tru_thap_phan';
    if (has('nhan') || has('chia')) return 'nhan_chia_thap_phan';
    return 'so_thap_phan';
  }
  if (has('nhan_chia_10') || has('nhan_voi_10') || has('chia_cho_10') ||
      has('nhan_10_100') || has('nhan_voi_0_1') || has('chia_cho_0_1')) {
    return 'nhan_chia_thap_phan';
  }
  if (has('loi_van') || has('hai_buoc') || has('bai_toan_thuc_te')) {
    return 'toan_loi_van';
  }
  if (has('doi_don_vi') || has('don_vi') || t == 'ha' || t == 'km2' ||
      has('km2_sang') || has('ha_sang') || has('m2_sang') ||
      has('cm2_sang') || has('dm2_sang')) {
    return 'doi_don_vi';
  }
  if (has('dien_tich') || has('chu_vi')) return 'dien_tich_chu_vi';
  if (has('bieu_do') || has('thong_ke') || has('xac_suat')) return 'thong_ke';
  if (has('hinh') || has('duong_tron') || has('ban_kinh') ||
      has('duong_kinh') || has('goc_vuong') || has('duong_thang')) {
    return 'hinh_hoc';
  }
  if (has('ti_so') || has('phan_tram') || has('ti_le')) return 'ti_so';
  if (has('the_tich')) return 'the_tich';
  if (has('thoi_gian') || has('van_toc') || has('quang_duong')) {
    return 'thoi_gian_van_toc';
  }
  if (has('so_tu_nhien') || has('stn') || has('doc_so') || has('viet_so') ||
      has('gia_tri_chu_so') || has('hang_cua_chu_so') || has('lam_tron') ||
      has('so_sanh') || has('nhan_biet') || has('thu_tu_thuc_hien') ||
      has('tinh_nhanh') || has('bieu_thuc') || has('chia_co_du') ||
      has('tong_theo_hang') || has('loi_hay_gap') || has('on_tap')) {
    return 'so_tu_nhien';
  }
  return t;
}

/// Tên hiển thị tiếng Việt có dấu của 13 kỹ năng chuẩn — chép đúng
/// trường "name" trong assets/config/skills.json (hàm thuần không
/// đọc asset nên giữ bảng cứng ở đây; sửa skills.json thì sửa cả
/// bảng này).
const skillDisplayNames = <String, String>{
  'so_tu_nhien': 'Số tự nhiên',
  'phan_so': 'Phân số',
  'so_thap_phan': 'Số thập phân',
  'cong_tru_thap_phan': 'Cộng trừ số thập phân',
  'nhan_chia_thap_phan': 'Nhân chia số thập phân',
  'doi_don_vi': 'Đổi đơn vị đo',
  'dien_tich_chu_vi': 'Diện tích và chu vi',
  'hinh_hoc': 'Hình học',
  'toan_loi_van': 'Toán có lời văn',
  'ti_so': 'Tỉ số và phần trăm',
  'the_tich': 'Thể tích',
  'thoi_gian_van_toc': 'Thời gian và vận tốc',
  'thong_ke': 'Thống kê',
};

/// Kỹ năng chuẩn thuộc chương trình từng lớp — bảng cứng, không
/// phụ thuộc nội dung đã tải về máy. Lọc thống kê/nhiệm vụ theo
/// bảng này để kỹ năng lớp khác (dữ liệu bẩn từ mini game, hồ sơ
/// cũ) không lọt sang bé (vụ Q lớp 3 bị giao nhiệm vụ «Số thập
/// phân» 09/12/2026: lọc cũ dựa vào câu hỏi đã tải, chưa tải
/// nội dung lớp 3 thì trả nguyên không lọc).
Set<String> skillsForGrade(int grade) => switch (grade) {
      3 => const {
          'so_tu_nhien',
          'phan_so',
          'doi_don_vi',
          'dien_tich_chu_vi',
          'hinh_hoc',
          'toan_loi_van',
          'thoi_gian_van_toc',
          'thong_ke',
        },
      4 => const {
          'so_tu_nhien',
          'phan_so',
          'doi_don_vi',
          'dien_tich_chu_vi',
          'hinh_hoc',
          'toan_loi_van',
          'ti_so',
          'thoi_gian_van_toc',
          'thong_ke',
        },
      _ => skillDisplayNames.keys.toSet(),
    };

/// Tên hiển thị của kỹ năng: 13 mã chuẩn tra [skillDisplayNames]
/// (tiếng Việt có dấu, khớp skills.json); mã lạ ngoài 13 mã thì
/// rút từ tag như cũ: bỏ gạch dưới, viết hoa chữ đầu.
String prettySkillName(String skillId) {
  final known = skillDisplayNames[skillId];
  if (known != null) return known;
  final s = skillId.replaceAll('_', ' ').trim();
  if (s.isEmpty) return skillId;
  return s[0].toUpperCase() + s.substring(1);
}
