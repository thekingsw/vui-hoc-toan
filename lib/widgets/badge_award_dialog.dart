import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/badge_service.dart';
import '../theme/game_theme.dart';
import 'badge_frame.dart';
import '../game/mascot/mascot_controller.dart';

/// Khoảnh khắc nhận huy hiệu (DESIGN F4.4, bản gọn): khung scale pop,
/// tên + bậc, xu, nút «Tuyệt vời!». Âm badge + rung do nơi gọi phát.
class BadgeAwardDialog extends ConsumerStatefulWidget {
  const BadgeAwardDialog({super.key, required this.award, required this.onClose});

  final BadgeAward award;
  final VoidCallback onClose;

  @override
  ConsumerState<BadgeAwardDialog> createState() => _BadgeAwardDialogState();
}

class _BadgeAwardDialogState extends ConsumerState<BadgeAwardDialog> {
  @override
  void initState() {
    super.initState();
    // Nhận huy hiệu: linh vật ngầu (F9 mục 3.3).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      fireMascotReaction(ref, MascotState.cool);
    });
  }

  @override
  Widget build(BuildContext context) {
    final award = widget.award;
    final onClose = widget.onClose;
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 32),
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0.3, end: 1),
        duration: const Duration(milliseconds: 550),
        curve: Curves.easeOutBack,
        builder: (context, scale, child) =>
            Transform.scale(scale: scale, child: child),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 16, offset: Offset(0, 6)),
            ],
          ),
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              BadgeFrame(
                icon: award.icon,
                tier: award.tier,
                earned: true,
                size: 120,
              ),
              const SizedBox(height: 12),
              Text(
                award.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Baloo2',
                  fontWeight: FontWeight.w800,
                  fontSize: 26,
                  color: GameColors.ink,
                ),
              ),
              if (award.subtitle.isNotEmpty)
                Text(
                  award.subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 16,
                    color: GameColors.mystery,
                  ),
                ),
              if (award.coins > 0) ...[
                const SizedBox(height: 8),
                Text(
                  '+${award.coins} xu!',
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                    color: GameColors.seaDeep,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              FilledButton(
                onPressed: onClose,
                style: FilledButton.styleFrom(
                  backgroundColor: GameColors.accent,
                  minimumSize: const Size.fromHeight(56),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
                child: const Text(
                  'Tuyệt vời!',
                  style: TextStyle(
                    fontFamily: 'Baloo2',
                    fontWeight: FontWeight.w700,
                    fontSize: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
