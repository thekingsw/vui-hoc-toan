import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../theme/game_theme.dart';

/// Banner «có bài học mới» nổi trên Home.
///
/// Khác SnackBar cũ (tự tắt sau vài giây, anh chưa kịp đọc/bấm):
/// banner này hiện tới khi người dùng bấm nút đóng X mới xóa
/// [dataUpdateNoticeProvider]. Nơi đặt banner chịu trách nhiệm
/// tránh che HUD/dock (Home đặt dưới HUD + thẻ Hôm nay).
class DataUpdateNoticeBanner extends ConsumerWidget {
  const DataUpdateNoticeBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final message = ref.watch(dataUpdateNoticeProvider);
    if (message == null) return const SizedBox.shrink();
    return Material(
      color: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: GameColors.seaDeep, width: 2.5),
          boxShadow: [
            BoxShadow(
              color: GameColors.seaDeep.withOpacity(0.22),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            const SizedBox(width: 14),
            const Icon(Icons.cloud_done_outlined,
                color: GameColors.seaDeep, size: 28),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  message,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: GameColors.ink,
                  ),
                ),
              ),
            ),
            IconButton(
              key: const ValueKey('data-update-banner-close'),
              tooltip: 'Đóng thông báo',
              icon: const Icon(Icons.close),
              color: GameColors.ink,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () {
                ref.read(dataUpdateNoticeProvider.notifier).state = null;
              },
            ),
          ],
        ),
      ),
    );
  }
}
