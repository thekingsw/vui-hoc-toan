// Logic thuần cho "Tip of the day" — mẹo lý thuyết ngắn hiện mỗi
// lần mở app. Không chạm DB/mạng — test được độc lập.
//
// Một tip: MỘT câu mẹo + ví dụ số, thật ngắn (≤ 90 ký tự) —
// không phải thẻ lý thuyết thu nhỏ (anh chốt chuẩn 08/12/2026),
// chia theo lớp, gắn 1 trong 13 kỹ năng chuẩn. Hình minh họa (nếu có)
// chỉ dùng kind figure đã có trong app (FigureView).

import 'dart:math' as math;

/// 13 mã kỹ năng chuẩn — cùng tập với skillDisplayNames.
const Set<String> kTipSkills = {
  'so_tu_nhien',
  'phan_so',
  'so_thap_phan',
  'cong_tru_thap_phan',
  'nhan_chia_thap_phan',
  'doi_don_vi',
  'dien_tich_chu_vi',
  'hinh_hoc',
  'toan_loi_van',
  'ti_so',
  'the_tich',
  'thoi_gian_van_toc',
  'thong_ke',
};

/// Kind figure cho phép trong tip — đúng các kind FigureView vẽ được.
const Set<String> kTipFigureKinds = {
  'triangle',
  'trapezoid',
  'circle',
  'rectangle',
  'square',
  'box',
  'cube',
  'pie',
};

/// Các lớp có tip (đợt 1: lớp 3 + lớp 5).
const Set<int> kTipGrades = {3, 5};

/// Một tip đã qua kiểm tra định dạng.
class DailyTip {
  const DailyTip({
    required this.id,
    required this.grade,
    required this.skill,
    required this.title,
    required this.body,
    this.islandOrder = 99,
    this.figure,
  });

  final String id;
  final int grade;
  final String skill;
  final String title;
  final String body;

  /// Thứ tự đảo bé phải HOÀN THÀNH trước khi tip được hiện
  /// (anh chốt 09/12/2026: gắn tip theo thứ tự đảo đã hoàn thành,
  /// không lọt chương trình). 99 = chưa gán, không bao giờ hiện.
  final int islandOrder;

  /// Map figure gốc (vd {"kind": "rectangle", "l": 12, "w": 8}).
  /// null = tip không có hình.
  final Map<String, dynamic>? figure;
}

/// Đọc tips.json (định dạng web Soạn bài publish):
/// {"grade_3": [...], "grade_5": [...]}. Mục lỗi bị bỏ riêng lẻ,
/// không bỏ cả file. Quy tắc: id không rỗng ≤ 64 ký tự; grade 3/5;
/// skill 1 trong 13 mã; title không rỗng ≤ 40 ký tự; body không
/// rỗng ≤ 90 ký tự (dài hơn bị loại); figure (nếu có) phải là
/// Map có kind hợp lệ.
List<DailyTip> parseTips(Object? json) {
  if (json is! Map) return const [];
  final result = <DailyTip>[];
  final seen = <String>{};
  for (final gradeKey in ['grade_3', 'grade_5']) {
    final raw = json[gradeKey];
    if (raw is! List) continue;
    for (final e in raw) {
      if (e is! Map) continue;
      final id = e['id'];
      if (id is! String || id.isEmpty || id.length > 64) continue;
      if (!seen.add(id)) continue;
      final gradeRaw = e['grade'];
      final grade = gradeRaw is num ? gradeRaw.toInt() : null;
      if (grade == null || !kTipGrades.contains(grade)) continue;
      final skill = e['skill'];
      if (skill is! String || !kTipSkills.contains(skill)) continue;
      final title = e['title'];
      if (title is! String ||
          title.trim().isEmpty ||
          title.trim().length > 40) {
        continue;
      }
      final body = e['body'];
      if (body is! String || body.trim().isEmpty || body.trim().length > 90) {
        continue;
      }
      // Thiếu island_order (dữ liệu cũ) thì coi như chưa gán: ẩn,
      // không lọt chương trình.
      final orderRaw = e['island_order'];
      final islandOrder = orderRaw is num ? orderRaw.toInt() : 99;
      Map<String, dynamic>? figure;
      final figRaw = e['figure'];
      if (figRaw != null) {
        if (figRaw is! Map) continue;
        final kind = figRaw['kind'];
        if (kind is! String || !kTipFigureKinds.contains(kind)) continue;
        figure = Map<String, dynamic>.from(figRaw);
      }
      result.add(DailyTip(
        id: id,
        grade: grade,
        skill: skill,
        title: title.trim(),
        body: body.trim(),
        islandOrder: islandOrder,
        figure: figure,
      ));
    }
  }
  return result;
}

/// Số giây ước tính để một bé đọc hết [body] (tip thật ngắn):
/// ~12 ký tự/giây, tối thiểu 4 giây, tối đa 8 giây mỗi tip.
/// Ba tip ở chế độ tự động chờ khoảng 12–20 giây.
int readSecondsFor(String body) {
  final seconds = (body.trim().length / 12).ceil();
  return math.min(8, math.max(4, seconds));
}

/// Giá trị cấu hình phụ huynh: tự động theo độ dài các tip.
const int tipReadSecondsAuto = -1;

/// Trần thời gian chờ ở chế độ tự động cho cả popup.
const int tipReadSecondsAutoCap = 60;

/// Tổng thời gian chờ đóng popup Tip theo cấu hình phụ huynh:
/// - [configuredSeconds] < 0: tự động, cộng ước tính từng tip
///   rồi kẹp trần [tipReadSecondsAutoCap] giây.
/// - [configuredSeconds] = 0: không chờ, đóng ngay.
/// - [configuredSeconds] > 0: cố định đúng số giây đó cho cả popup.
///
/// Đồng hồ này là MỘT đồng hồ tổng của popup, không phụ thuộc bé
/// đang đứng ở trang tip nào.
int tipPopupReadSeconds({
  required List<DailyTip> tips,
  required int configuredSeconds,
}) {
  if (configuredSeconds >= 0) return configuredSeconds;
  final total = tips.fold<int>(0, (sum, tip) => sum + readSecondsFor(tip.body));
  return math.min(tipReadSecondsAutoCap, total);
}

/// Chọn tip hiện trong popup lần mở app này (tối đa [count] tip).
///
/// - Chỉ tip đúng lớp [grade].
/// - Chỉ tip thuộc đảo bé ĐÃ HOÀN THÀNH: islandOrder của tip ≤
///   [completedIslandOrder] (thứ tự đảo cao nhất bé đã hoàn
///   thành). Anh chốt 09/12/2026 thay luật kỹ năng đã mở khóa
///   08/12 — kỹ năng gộp quá rộng (tỉ số + phần trăm chung mã)
///   nên tip học kỳ 2 lọt vào học kỳ 1. Bé chưa hoàn thành đảo
///   nào vẫn xem được tip đảo 1 (ôn tập đầu năm).
/// - Bỏ tip đã hiện trong 7 ngày gần nhất ([shownRecentIds]).
/// - Ưu tiên tip thuộc kỹ năng yếu nhất của bé ([weakestSkill],
///   null = chưa có dữ liệu yếu) rồi tới các tip còn lại.
/// - Trong mỗi nhóm, xáo trộn bằng [random] (mặc định Random())
///   để bé không gặp cùng thứ tự mỗi lần.
List<DailyTip> pickDailyTips({
  required List<DailyTip> all,
  required int grade,
  required int completedIslandOrder,
  String? weakestSkill,
  Set<String> shownRecentIds = const {},
  int count = 3,
  math.Random? random,
}) {
  final rng = random ?? math.Random();
  final maxOrder = math.max(1, completedIslandOrder);
  final pool = all
      .where((t) =>
          t.grade == grade &&
          !shownRecentIds.contains(t.id) &&
          t.islandOrder <= maxOrder)
      .toList();
  if (pool.isEmpty) return const [];
  final weak = <DailyTip>[];
  final rest = <DailyTip>[];
  for (final t in pool) {
    if (weakestSkill != null && t.skill == weakestSkill) {
      weak.add(t);
    } else {
      rest.add(t);
    }
  }
  weak.shuffle(rng);
  rest.shuffle(rng);
  return [...weak, ...rest].take(count).toList();
}
