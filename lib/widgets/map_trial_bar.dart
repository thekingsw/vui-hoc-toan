// Thanh «Đang xem thử» trên bản đồ: bé xem thử chủ đề bản đồ /
// bạn đồng hành chưa mua (áp tạm, không trừ xu, không lưu).
// Chạm vào thanh là thoát xem thử, về đúng món đang dùng thật.
// Widget thuần (nhận tham số) để test tràn.

import 'package:flutter/material.dart';

import '../theme/game_theme.dart';

class MapTrialBar extends StatelessWidget {
  const MapTrialBar({
    super.key,
    required this.label,
    required this.onExit,
  });

  /// Tên món đang xem thử (chủ đề hoặc bạn đồng hành).
  final String label;

  /// Thoát xem thử.
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(24),
        onTap: onExit,
        child: Ink(
          decoration: BoxDecoration(
            color: GameColors.seaDeep.withOpacity(0.92),
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: GameColors.ink.withOpacity(0.25),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.visibility, color: Colors.white, size: 20),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    'Đang xem thử: $label — chạm để thoát',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(Icons.close, color: Colors.white, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
