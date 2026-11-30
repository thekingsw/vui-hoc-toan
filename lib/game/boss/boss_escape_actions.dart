import 'package:flutter/material.dart';

import '../../theme/game_theme.dart';

/// Hai nút khi boss chạy thoát (< 6 đúng) ở màn Thử thách —
/// DESIGN F5.4: «Làm lại» (56 dp, accent) và «Ôn bài» (seaDeep),
/// xếp dọc. Dòng chữ «{Tên boss} chạy mất rồi!...» do BossArena
/// hiện sẵn khi finished == escaped nên widget này không lặp lại.
class BossEscapeActions extends StatelessWidget {
  const BossEscapeActions({
    super.key,
    required this.onRetry,
    required this.onReview,
  });

  /// Rút bộ câu boss mới và làm lại ngay tại màn Thử thách.
  final VoidCallback onRetry;

  /// Quay về màn đảo để ôn bài.
  final VoidCallback onReview;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 56,
          child: ElevatedButton(
            onPressed: onRetry,
            style: ElevatedButton.styleFrom(
              backgroundColor: GameColors.accent,
              foregroundColor: Colors.white,
            ),
            child: const Text('Làm lại', style: TextStyle(fontSize: 19)),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 56,
          child: ElevatedButton(
            onPressed: onReview,
            style: ElevatedButton.styleFrom(
              backgroundColor: GameColors.seaDeep,
              foregroundColor: Colors.white,
            ),
            child: const Text('Ôn bài', style: TextStyle(fontSize: 19)),
          ),
        ),
      ],
    );
  }
}
