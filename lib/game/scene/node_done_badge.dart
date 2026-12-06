import 'package:flutter/material.dart';

import '../../theme/game_theme.dart';

/// Dấu hiệu đã học ở góc node bài trên màn đảo: sao vàng khi đã
/// xong ít nhất 1 lượt Luyện tập của bài; tick xanh khi đã xem
/// thẻ học mà chưa luyện xong. Bài chưa học: nơi gọi không dựng
/// widget này.
class NodeDoneBadge extends StatelessWidget {
  const NodeDoneBadge({super.key, required this.practiced, this.onSnow = false});

  /// true = đã luyện tập xong (sao vàng); false = đã xem thẻ học
  /// (tick xanh).
  final bool practiced;

  /// Đang ở nền tuyết của event mùa đông: vòng trắng bị chìm vào
  /// tuyết nên đổi nền xanh đậm + viền trắng cho nổi; hết event
  /// quay lại vòng trắng như cũ.
  final bool onSnow;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 26,
      height: 26,
      decoration: BoxDecoration(
        color: onSnow ? const Color(0xFF006064) : Colors.white,
        shape: BoxShape.circle,
        border: Border.all(
          color: onSnow
              ? Colors.white
              : practiced
                  ? const Color(0xFFFFCA28)
                  : GameColors.correct,
          width: 2,
        ),
      ),
      child: Icon(
        practiced ? Icons.star : Icons.check,
        size: 17,
        color: onSnow
            ? practiced
                ? const Color(0xFFFFCA28)
                : Colors.white
            : practiced
                ? const Color(0xFFFFA000)
                : GameColors.correct,
      ),
    );
  }
}
