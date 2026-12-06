import 'package:flutter/material.dart';

/// Nhãn «Mới» đỏ ở góc thẻ vật phẩm cửa hàng (vật phẩm đợt cập
/// nhật mới thêm, bé chưa xem qua). Đỏ đậm 0xFFD32F2F để chữ
/// trắng đạt tương phản ≥4.5:1 (chuẩn ui_ux_pro_max, cùng màu
/// badge số trên dock).
class NewItemChip extends StatelessWidget {
  const NewItemChip({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFFD32F2F),
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Text(
        'Mới',
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.bold,
          color: Colors.white,
          height: 1,
        ),
      ),
    );
  }
}
