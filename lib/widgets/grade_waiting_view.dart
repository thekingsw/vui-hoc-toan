import 'package:flutter/material.dart';

import '../providers/app_providers.dart' show MascotMood;
import '../theme/game_theme.dart';
import 'mascot.dart';

/// Màn chờ tải nội dung theo lớp (Đợt 4 bước 2): hồ sơ lớp 3/4 chưa
/// có đảo nào của lớp mình đã tải về thì hiện thẻ này thay cho bản
/// đồ — tuyệt đối không hiện nhầm đảo lớp 5. Có nút «Thử tải lại»
/// để kiểm tra dữ liệu mới từ máy 92.
class GradeWaitingView extends StatelessWidget {
  const GradeWaitingView({
    super.key,
    required this.grade,
    required this.onRetry,
    this.checking = false,
  });

  /// Lớp của hồ sơ đang chọn (3/4/5).
  final int grade;

  /// Bấm «Thử tải lại»: kiểm tra + tải dữ liệu của lớp này.
  final VoidCallback onRetry;

  /// Đang kiểm tra tải dữ liệu (nút hiện vòng quay, không bấm được).
  final bool checking;

  @override
  Widget build(BuildContext context) {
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
              Text(
                'Đảo lớp $grade đang được chuẩn bị,\ncon chờ ba xuất bản nhé!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: GameColors.ink,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Khi có bài học mới cho lớp $grade, con bấm nút dưới '
                'đây để tải về nhé.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: GameColors.ink.withOpacity(0.72),
                ),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed: checking ? null : onRetry,
                  icon: checking
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2.5),
                        )
                      : const Icon(Icons.refresh),
                  label: Text(
                    checking ? 'Đang kiểm tra…' : 'Thử tải lại',
                    style: const TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: GameColors.accent,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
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
