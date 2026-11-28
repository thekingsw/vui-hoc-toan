import 'package:flutter/material.dart';

/// Bảng màu game (SPEC giao diện mục 1) — mọi widget lấy màu từ đây,
/// không rải mã màu trong widget.
class GameColors {
  static const seaLight = Color(0xFF4FC3F7);
  static const seaDeep = Color(0xFF0288D1);
  static const sand = Color(0xFFFFE0A3);
  static const grass = Color(0xFF7CB342);
  static const accent = Color(0xFFFF8F00);
  static const correct = Color(0xFF43A047);
  static const wrongSoft = Color(0xFFFB8C00);
  static const ink = Color(0xFF263238);
  static const fog = Color(0xFFF5F7F8);
  static const mystery = Color(0xFF90A4AE);
}

/// Kích thước dùng chung.
class GameSizes {
  /// Nút bấm tối thiểu cho trẻ (SPEC: ≥ 56 dp).
  static const minButton = 56.0;

  /// Cỡ chữ câu hỏi tối thiểu (SPEC: ≥ 20 sp).
  static const questionFont = 20.0;
}

/// Token chuyển động (DESIGN mục 0.3) — mọi hoạt hình lấy từ đây,
/// không rải số trong widget.
class GameMotion {
  static const fast = Duration(milliseconds: 120); // nảy nút, nháy
  static const base = Duration(milliseconds: 220); // chuyển trạng thái
  static const slow = Duration(milliseconds: 400); // panel trượt, thanh tiến độ
  static const ceremony = Duration(milliseconds: 2200); // khoảnh khắc «Lớn»
  static const pop = Curves.easeOutBack; // xuất hiện kiểu nảy
  static const settle = Curves.easeOutCubic; // dừng êm
  static const bob = Duration(milliseconds: 2400); // nhấp nhô vô hạn
}
