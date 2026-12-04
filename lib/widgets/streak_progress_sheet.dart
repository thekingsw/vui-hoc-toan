import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/game_image.dart';
import '../providers/app_providers.dart';
import '../services/quest_logic.dart';
import '../theme/game_theme.dart';

/// Bảng tiến trình chuỗi ngày (chạm chip ngọn lửa trên HUD):
/// đã liên tiếp bao nhiêu ngày, thanh tiến trình tới mốc kế,
/// còn mấy ngày nữa tới rương nào, hàng 4 rương theo mốc
/// (đồng/bạc/vàng/kim cương) với trạng thái đã mở/chưa.
class StreakProgressSheet extends ConsumerWidget {
  const StreakProgressSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(streakProvider).valueOrNull;
    final current = streak?.current ?? 0;
    final next = nextMilestone(current);
    final prev = previousMilestone(current);
    // Tiến độ từ mốc trước tới mốc kế (đã qua mốc 30 thì đầy).
    final progress = next == null
        ? 1.0
        : ((current - prev) / (next - prev)).clamp(0.0, 1.0);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '🔥 $current ngày liên tiếp',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Baloo2',
                fontSize: 26,
                fontWeight: FontWeight.w800,
                color: GameColors.ink,
              ),
            ),
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 14,
                backgroundColor: GameColors.seaLight.withOpacity(0.35),
                valueColor:
                    const AlwaysStoppedAnimation<Color>(GameColors.accent),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              next == null
                  ? 'Đã mở hết rương tháng này!'
                  : 'Còn ${next - current} ngày nữa tới ${streakChestName(next)}',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: GameColors.seaDeep,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                for (final m in streakMilestones) ...[
                  if (m != streakMilestones.first) const SizedBox(width: 8),
                  Expanded(child: _chestCell(m, opened: current >= m)),
                ],
              ],
            ),
            const SizedBox(height: 18),
            SizedBox(
              height: 56,
              child: FilledButton(
                style: FilledButton.styleFrom(
                    backgroundColor: GameColors.accent),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Tuyệt!', style: TextStyle(fontSize: 18)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _chestCell(int milestone, {required bool opened}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Opacity(
          opacity: opened ? 1.0 : 0.45,
          child: GameImage(
            assetPath: streakChestAsset(milestone, open: opened),
            width: 64,
            height: 64,
            fallback: Icon(
              opened ? Icons.lock_open : Icons.lock,
              size: 48,
              color: GameColors.accent,
            ),
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            streakChestName(milestone),
            maxLines: 1,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: GameColors.ink,
            ),
          ),
        ),
        Text(
          '$milestone ngày',
          style: const TextStyle(fontSize: 12, color: GameColors.mystery),
        ),
        if (opened)
          const Icon(Icons.check_circle, size: 16, color: GameColors.correct),
      ],
    );
  }
}
