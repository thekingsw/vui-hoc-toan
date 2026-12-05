import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/game_image.dart';
import '../theme/game_theme.dart';

/// Chai thư trên bản đồ (DESIGN F3.2). Thuần hiển thị:
/// - Có thư chưa mở: nhấp nhô ±4dp theo bob 2,4s, xoay ±4°,
///   quầng sáng vàng nhịp thở + dấu «!».
/// - Không có thư mới: mờ 50%, đứng yên.
/// Vùng chạm 72×72dp.
class BottleWidget extends StatefulWidget {
  const BottleWidget({
    super.key,
    required this.hasUnopened,
    required this.onTap,
  });

  final bool hasUnopened;
  final VoidCallback onTap;

  @override
  State<BottleWidget> createState() => _BottleWidgetState();
}

class _BottleWidgetState extends State<BottleWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (widget.hasUnopened) _ctrl.repeat();
  }

  @override
  void didUpdateWidget(BottleWidget old) {
    super.didUpdateWidget(old);
    if (widget.hasUnopened && !_ctrl.isAnimating) {
      _ctrl.repeat();
    } else if (!widget.hasUnopened && _ctrl.isAnimating) {
      _ctrl.stop();
      _ctrl.value = 0;
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: widget.onTap,
      child: SizedBox(
        width: 72,
        height: 72,
        child: AnimatedBuilder(
          animation: _ctrl,
          builder: (context, child) {
            final t = _ctrl.value * 2 * math.pi;
            final dy = widget.hasUnopened ? math.sin(t) * 4 : 0.0;
            final rot = widget.hasUnopened ? math.sin(t) * 0.07 : 0.0;
            final glow = widget.hasUnopened
                ? 0.2 + 0.3 * (0.5 + 0.5 * math.sin(t * 1.5))
                : 0.0;
            return Transform.translate(
              offset: Offset(0, dy),
              child: Transform.rotate(
                angle: rot,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    if (widget.hasUnopened)
                      Container(
                        width: 64,
                        height: 64,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: GameColors.accent.withOpacity(glow),
                        ),
                      ),
                    Opacity(
                      opacity: widget.hasUnopened ? 1 : 0.5,
                      child: Image(
                        image: gameImageProvider(
                            'assets/images/ui/bottle.webp'),
                        width: 64,
                        fit: BoxFit.contain,
                      ),
                    ),
                    if (widget.hasUnopened)
                      Positioned(
                        top: 2,
                        right: 6,
                        child: Container(
                          width: 18,
                          height: 18,
                          decoration: const BoxDecoration(
                            color: GameColors.accent,
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: const Text(
                            '!',
                            style: TextStyle(
                              fontFamily: 'Baloo2',
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
