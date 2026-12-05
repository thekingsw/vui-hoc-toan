import 'package:flutter/material.dart';

import '../providers/app_providers.dart' show MascotMood;
import '../services/asset_logic.dart';
import '../services/asset_pack_service.dart';
import '../theme/game_theme.dart';
import 'mascot.dart';

/// Màn tải gói asset (phase event): lần đầu mở app hoặc khi gói
/// asset có bản mới, app tải hình ảnh từ máy 92 về trước khi vào
/// bản đồ. Hiện thanh tiến trình + %; tải lỗi thì giữ gói cũ (nếu
/// có) và cho bấm «Thử lại».
class AssetDownloadView extends StatelessWidget {
  const AssetDownloadView({
    super.key,
    required this.progress,
    this.errorText,
    this.onRetry,
  });

  /// Tiến trình hiện tại; null = đang kiểm tra.
  final AssetDownloadProgress? progress;

  /// Thông báo khi tải chưa xong (null = đang tải êm).
  final String? errorText;

  /// Bấm «Thử lại» khi có lỗi.
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final p = progress;
    final fraction = p?.fraction ?? 0;
    final percent = (fraction * 100).round();
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 420),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.95),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: GameColors.accent, width: 3),
            boxShadow: [
              BoxShadow(
                color: GameColors.seaDeep.withOpacity(0.25),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const MascotWidget(mood: MascotMood.excited, size: 120),
              const SizedBox(height: 16),
              const Text(
                'Đang chuẩn bị hình ảnh\ncho chuyến đi nhé!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: GameColors.ink,
                ),
              ),
              const SizedBox(height: 20),
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: LinearProgressIndicator(
                  value: p == null ? null : fraction,
                  minHeight: 14,
                  backgroundColor: GameColors.fog,
                  color: GameColors.accent,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                p == null
                    ? 'Đang kiểm tra...'
                    : 'Đã tải $percent% (${formatAssetSize(p.downloadedBytes)} / ${formatAssetSize(p.totalBytes)})',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: GameColors.ink.withOpacity(0.75),
                ),
              ),
              if (errorText != null) ...[
                const SizedBox(height: 14),
                Text(
                  errorText!,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    color: GameColors.ink.withOpacity(0.8),
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Thử lại'),
                    style: FilledButton.styleFrom(
                      backgroundColor: GameColors.accent,
                      textStyle: const TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
