// Danh mục đảo theo lớp — lớp 5 bám bảng mục 3 của SPEC, lớp 3 bám
// mục 1 của SPEC_data_generation_lop3.md (chuẩn duy nhất).
// Đảo nào chưa có dữ liệu trong kho nội dung thì hiện "Sắp có".
// Thứ tự (order) tính riêng trong từng lớp: đảo đầu tiên của mỗi
// lớp luôn mở, các đảo sau mở theo thứ tự trong lớp đó.

class IslandMeta {
  const IslandMeta({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.order,
    required this.colorValue,
    this.grade = 5,
  });

  final String id;
  final String title;
  final String subtitle;

  /// Thứ tự trong lớp của đảo (1 = đảo đầu tiên của lớp đó).
  final int order;

  /// Màu chủ đạo của đảo (ARGB).
  final int colorValue;

  /// Lớp của đảo (Đợt 4). Mặc định 5 cho 12 đảo cũ.
  final int grade;
}

const List<IslandMeta> islandCatalog = [
  // ---- Lớp 5 (12 đảo) ----
  IslandMeta(
    id: 'on_tap_bo_sung',
    title: 'Đảo Ôn Tập',
    subtitle: 'Số tự nhiên, phân số, hỗn số',
    order: 1,
    colorValue: 0xFF2E7D32,
  ),
  IslandMeta(
    id: 'so_thap_phan',
    title: 'Đảo Số Thập Phân',
    subtitle: 'Khái niệm, so sánh, đổi đơn vị, làm tròn',
    order: 2,
    colorValue: 0xFF1565C0,
  ),
  IslandMeta(
    id: 'don_vi_dien_tich',
    title: 'Đảo Diện Tích',
    subtitle: 'km², héc-ta, bảng đơn vị đo diện tích',
    order: 3,
    colorValue: 0xFF6A1B9A,
  ),
  IslandMeta(
    id: 'phep_tinh_thap_phan',
    title: 'Đảo Phép Tính',
    subtitle: 'Cộng, trừ, nhân, chia số thập phân',
    order: 4,
    colorValue: 0xFFE65100,
  ),
  IslandMeta(
    id: 'hinh_phang',
    title: 'Đảo Hình Phẳng',
    subtitle: 'Tam giác, hình thang, hình tròn',
    order: 5,
    colorValue: 0xFF00838F,
  ),
  IslandMeta(
    id: 'on_tap_hk1',
    title: 'Đảo Ôn Học Kì 1',
    subtitle: 'Ôn tập tổng hợp học kì 1',
    order: 6,
    colorValue: 0xFF5D4037,
  ),
  IslandMeta(
    id: 'ti_so',
    title: 'Đảo Tỉ Số',
    subtitle: 'Tỉ số, phần trăm, tỉ lệ bản đồ',
    order: 7,
    colorValue: 0xFFC62828,
  ),
  IslandMeta(
    id: 'the_tich',
    title: 'Đảo Thể Tích',
    subtitle: 'cm³, dm³, m³',
    order: 8,
    colorValue: 0xFF283593,
  ),
  IslandMeta(
    id: 'hinh_khoi',
    title: 'Đảo Hình Khối',
    subtitle: 'Diện tích, thể tích hình hộp, hình lập phương',
    order: 9,
    colorValue: 0xFF4E342E,
  ),
  IslandMeta(
    id: 'thoi_gian_van_toc',
    title: 'Đảo Chuyển Động',
    subtitle: 'Thời gian, vận tốc, quãng đường',
    order: 10,
    colorValue: 0xFF00695C,
  ),
  IslandMeta(
    id: 'thong_ke_xac_suat',
    title: 'Đảo Thống Kê',
    subtitle: 'Biểu đồ hình quạt, tỉ số lặp lại',
    order: 11,
    colorValue: 0xFFAD1457,
  ),
  IslandMeta(
    id: 'on_tap_cuoi_nam',
    title: 'Đảo Ôn Cuối Năm',
    subtitle: 'Ôn tập tổng hợp cả năm',
    order: 12,
    colorValue: 0xFF37474F,
  ),
  // ---- Lớp 3 (16 đảo, SPEC_data_generation_lop3.md mục 1) ----
  IslandMeta(
    id: 'lop3_on_tap_bo_sung',
    title: 'Đảo Ôn Tập',
    subtitle: 'Ôn tập và bổ sung',
    order: 1,
    colorValue: 0xFF43A047,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_bang_nhan_chia',
    title: 'Đảo Bảng Nhân Chia',
    subtitle: 'Bảng nhân, bảng chia',
    order: 2,
    colorValue: 0xFF1E88E5,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_hinh_phang_hinh_khoi',
    title: 'Đảo Hình Học',
    subtitle: 'Hình phẳng, hình khối',
    order: 3,
    colorValue: 0xFF8E24AA,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_nhan_chia_100',
    title: 'Đảo Nhân Chia 100',
    subtitle: 'Phép nhân, phép chia trong phạm vi 100',
    order: 4,
    colorValue: 0xFFFB8C00,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_don_vi_do',
    title: 'Đảo Đơn Vị Đo',
    subtitle: 'Mi-li-mét, gam, mi-li-lít, nhiệt độ',
    order: 5,
    colorValue: 0xFF00ACC1,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_nhan_chia_1000',
    title: 'Đảo Nhân Chia 1000',
    subtitle: 'Phép nhân, phép chia trong phạm vi 1000',
    order: 6,
    colorValue: 0xFFD81B60,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_on_tap_hk1',
    title: 'Đảo Ôn Học Kì 1',
    subtitle: 'Ôn tập học kì 1',
    order: 7,
    colorValue: 0xFF6D4C41,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_so_den_10000',
    title: 'Đảo Số Đến 10000',
    subtitle: 'Các số đến 10000',
    order: 8,
    colorValue: 0xFF3949AB,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_chu_vi_dien_tich',
    title: 'Đảo Chu Vi Diện Tích',
    subtitle: 'Chu vi, diện tích',
    order: 9,
    colorValue: 0xFF00897B,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_phep_tinh_10000',
    title: 'Đảo Phép Tính 10000',
    subtitle: 'Cộng, trừ, nhân, chia trong phạm vi 10000',
    order: 10,
    colorValue: 0xFFF4511E,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_so_den_100000',
    title: 'Đảo Số Đến 100000',
    subtitle: 'Các số đến 100000',
    order: 11,
    colorValue: 0xFF5E35B1,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_cong_tru_100000',
    title: 'Đảo Cộng Trừ 100000',
    subtitle: 'Cộng, trừ trong phạm vi 100000',
    order: 12,
    colorValue: 0xFF7CB342,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_dong_ho_tien',
    title: 'Đảo Đồng Hồ Và Tiền',
    subtitle: 'Đồng hồ, tháng-năm, tiền',
    order: 13,
    colorValue: 0xFFFFB300,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_nhan_chia_100000',
    title: 'Đảo Nhân Chia 100000',
    subtitle: 'Nhân, chia trong phạm vi 100000',
    order: 14,
    colorValue: 0xFF039BE5,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_thong_ke_xac_suat',
    title: 'Đảo Thống Kê',
    subtitle: 'Thống kê, xác suất',
    order: 15,
    colorValue: 0xFFC0CA33,
    grade: 3,
  ),
  IslandMeta(
    id: 'lop3_on_tap_cuoi_nam',
    title: 'Đảo Ôn Cuối Năm',
    subtitle: 'Ôn tập cuối năm',
    order: 16,
    colorValue: 0xFF546E7A,
    grade: 3,
  ),
];

/// Các đảo thuộc lớp [grade], xếp theo thứ tự trong lớp.
/// Lớp chưa có danh mục (ví dụ lớp 4) → danh sách rỗng.
List<IslandMeta> catalogForGrade(int grade) {
  final result = islandCatalog.where((m) => m.grade == grade).toList()
    ..sort((a, b) => a.order.compareTo(b.order));
  return result;
}

/// Id các đảo thuộc lớp [grade] theo thứ tự trong lớp.
List<String> islandOrderIdsForGrade(int grade) =>
    catalogForGrade(grade).map((i) => i.id).toList();

/// Id 12 đảo lớp 5 theo thứ tự (giữ cho code cũ chưa phân lớp).
List<String> get islandOrderIds => islandOrderIdsForGrade(5);
