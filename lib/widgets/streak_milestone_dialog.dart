import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/effects/confetti_burst.dart';
import '../game/game_image.dart';
import '../providers/app_providers.dart';
import '../services/haptic_service.dart';
import '../services/quest_logic.dart';
import '../theme/game_theme.dart';
import '../game/mascot/mascot_controller.dart';

/// Khoảnh khắc mốc chuỗi 3/7/14/30 ngày (tầng «Lớn»): rương theo
/// mốc (đồng/bạc/vàng/kim cương) rung nhẹ rồi bật mở, pháo giấy,
/// âm mở rương, hiện số xu nhận. Tự đóng sau 5 giây.
/// reduce_effects: hiện thẳng rương đã mở, không rung/pháo.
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
  late final AnimationController _shake;
  Timer? _openTimer;
  Timer? _autoClose;
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    _shake = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final reduce = ref.read(reduceEffectsProvider);
      if (reduce) {
        // Giảm hiệu ứng: mở thẳng, vẫn có âm + rung nhẹ.
        _open();
      } else {
        _shake.forward();
        _openTimer = Timer(const Duration(milliseconds: 700), _open);
      }
      // Mốc chuỗi: linh vật xoay (F9 mục 3.3).
      fireMascotReaction(ref, MascotState.spin);
    });
    _autoClose = Timer(const Duration(seconds: 5), () {
      if (mounted) Navigator.of(context).pop();
    });
  }

  void _open() {
    if (!mounted || _opened) return;
    setState(() => _opened = true);
    ref.read(soundServiceProvider).playChest();
    ref.read(hapticServiceProvider).fire(HapticEvent.chest);
  }

  @override
  void dispose() {
    _shake.dispose();
    _openTimer?.cancel();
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
                AnimatedBuilder(
                  animation: _shake,
                  builder: (_, child) {
                    // Rung nhẹ rương đóng trước khi mở.
                    final dx = (!reduce && !_opened && _shake.isAnimating)
                        ? math.sin(_shake.value * math.pi * 6) *
                            5 *
                            (1 - _shake.value)
                        : 0.0;
                    return Transform.translate(
                        offset: Offset(dx, 0), child: child);
                  },
                  child: GameImage(
                    assetPath:
                        streakChestAsset(widget.days, open: _opened),
                    width: 150,
                    height: 150,
                    fallback: Icon(
                      _opened ? Icons.lock_open : Icons.lock,
                      size: 110,
                      color: GameColors.accent,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '${widget.days} ngày liên tiếp!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontSize: 26,
                    fontWeight: FontWeight.w800,
                    color: GameColors.accent,
                  ),
                ),
                Text(
                  streakChestName(widget.days),
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: GameColors.ink,
                  ),
                ),
                if (reward > 0) ...[
                  const SizedBox(height: 6),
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
          if (!reduce && _opened)
            const Positioned.fill(child: IgnorePointer(child: ConfettiBurst())),
        ],
      ),
    );
  }
}
