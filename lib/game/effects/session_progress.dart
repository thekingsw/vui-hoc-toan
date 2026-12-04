import 'package:flutter/material.dart';

import '../../services/practice_flow_logic.dart';
import '../../theme/game_theme.dart';

/// Thanh tiến trình của một lượt trả lời (đợt A+B): bắt đầu đã
/// đầy sẵn 15% (endowed progress), tăng tới 100% ở câu cuối;
/// 2 câu cuối hiện chữ cổ vũ «Sắp thắng rồi!». Widget thuần —
/// màn cha truyền [done] (số câu đã trả lời xong) và [total].
class SessionProgressBar extends StatelessWidget {
  const SessionProgressBar({
    super.key,
    required this.done,
    required this.total,
  });

  final int done;
  final int total;

  @override
  Widget build(BuildContext context) {
    final progress = sessionProgress(done, total);
    final nearFinish = isNearFinish(done, total) && done < total;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 10,
            backgroundColor: GameColors.seaLight.withOpacity(0.35),
            valueColor:
                const AlwaysStoppedAnimation<Color>(GameColors.accent),
          ),
        ),
        if (nearFinish) ...[
          const SizedBox(height: 4),
          const Text(
            'Sắp thắng rồi!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontFamily: 'Baloo2',
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: GameColors.accent,
            ),
          ),
        ],
      ],
    );
  }
}
