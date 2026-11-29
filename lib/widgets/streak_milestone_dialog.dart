import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/effects/confetti_burst.dart';
import '../providers/app_providers.dart';
import '../services/haptic_service.dart';
import '../services/quest_logic.dart';
import '../theme/game_theme.dart';
import '../game/mascot/mascot_controller.dart';

/// Khoảnh khắc mốc chuỗi 3/7/14/30 ngày (DESIGN F2.5 — tầng «Lớn»):
/// lửa bùng lên, số ngày đếm lên, xu thưởng, tự đóng sau 5 giây.
class StreakMilestoneDialog extends ConsumerStatefulWidget {
  const StreakMilestoneDialog({super.key, required this.days});

  final int days;

  @override
  ConsumerState<StreakMilestoneDialog> createState() =>
      _StreakMilestoneDialogState();
}

class _StreakMilestoneDialogState
    extends ConsumerState<StreakMilestoneDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _count;
  Timer? _autoClose;

  @override
  void initState() {
    super.initState();
    _count = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..forward();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(soundServiceProvider).playBadge();
      ref.read(hapticServiceProvider).fire(HapticEvent.chest);
      // Mốc chuỗi: linh vật xoay (F9 mục 3.3).
      fireMascotReaction(ref, MascotState.spin);
    });
    _autoClose = Timer(const Duration(seconds: 5), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  @override
  void dispose() {
    _count.dispose();
    _autoClose?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reward = streakRewardFor(widget.days);
    final reduce = ref.watch(reduceEffectsProvider);
    return Dialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.4, end: 1.0),
                  duration: const Duration(milliseconds: 500),
                  curve: GameMotion.pop,
                  builder: (_, scale, child) =>
                      Transform.scale(scale: scale, child: child),
                  child: const Text('🔥', style: TextStyle(fontSize: 90)),
                ),
                AnimatedBuilder(
                  animation: _count,
                  builder: (_, __) {
                    final n = (widget.days * _count.value).round();
                    return Text(
                      '$n',
                      style: const TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 56,
                        fontWeight: FontWeight.w800,
                        color: GameColors.accent,
                      ),
                    );
                  },
                ),
                Text(
                  '${widget.days} ngày liên tiếp!',
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: GameColors.ink,
                  ),
                ),
                if (reward > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    '+$reward xu',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      color: GameColors.seaDeep,
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                SizedBox(
                  height: 56,
                  width: double.infinity,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                        backgroundColor: GameColors.accent),
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Tuyệt!',
                        style: TextStyle(fontSize: 18)),
                  ),
                ),
              ],
            ),
          ),
          if (!reduce)
            const Positioned.fill(child: IgnorePointer(child: ConfettiBurst())),
        ],
      ),
    );
  }
}
