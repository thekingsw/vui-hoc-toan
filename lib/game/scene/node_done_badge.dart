import 'package:flutter/material.dart';

import '../../theme/game_theme.dart';

/// Dấu hiệu đã học ở góc node bài trên màn đảo: sao vàng khi đã
/// xong ít nhất 1 lượt Luyện tập của bài; tick xanh khi đã xem
/// thẻ học mà chưa luyện xong. Bài chưa học: nơi gọi không dựng
/// widget này.
class NodeDoneBadge extends StatelessWidget {
  const NodeDoneBadge({super.key, required this.practiced});

  /// true = đã luyện tập xong (sao vàng); false = đã xem thẻ học
  /// (tick xanh).
  final bool practiced;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: practiced ? const Color(0xFFFFCA28) : GameColors.correct,
          width: 2,
        ),
      ),
      child: Icon(
        practiced ? Icons.star : Icons.check,
        size: 17,
        color: practiced ? const Color(0xFFFFA000) : GameColors.correct,
      ),
    );
  }
}
