import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/game_image.dart';
import '../providers/app_providers.dart';
import '../services/haptic_service.dart';
import '../services/quest_logic.dart';
import '../theme/game_theme.dart';
import 'streak_milestone_dialog.dart';

/// Bảng tiến trình chuỗi ngày (chạm chip ngọn lửa trên HUD):
/// đường mốc thưởng kiểu battle pass — thanh dài 0 → 30 ngày,
/// 4 rương (đồng/bạc/vàng/kim cương) nằm ngay trên các mốc,
/// ngọn lửa đánh dấu vị trí hiện tại.
class StreakProgressSheet extends ConsumerWidget {
  const StreakProgressSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streak = ref.watch(streakProvider).valueOrNull;
    final current = streak?.current ?? 0;
    final next = nextMilestone(current);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.local_fire_department,
                  size: 30,
                  color: GameColors.accent,
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Text(
                    '$current ngày liên tiếp',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      color: GameColors.ink,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            _RewardTrack(current: current, next: next),
            const SizedBox(height: 12),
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
            const SizedBox(height: 16),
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
}

enum _ChestState { opened, next, locked }

/// Đường mốc thưởng: rương phía trên thanh, chấm mốc trên thanh,
/// nhãn số ngày + tên rương phía dưới, ngọn lửa ở vị trí hiện tại.
class _RewardTrack extends ConsumerWidget {
  const _RewardTrack({required this.current, required this.next});

  final int current;
  final int? next;

  static const double _chestSize = 56; // vùng chạm
  static const double _chestImageSize = 48; // ảnh (nhỏ hơn vùng chạm
  // để 2 mốc gần nhau 3–7 không đè hình lên nhau)
  static const double _chestZone = 64;
  static const double _trackZone = 28;
  static const double _barHeight = 14;
  static const double _pillZone = 20;
  static const double _labelZone = 36;
  static const double _labelWidth = 64;

  static const double _trackTop = _chestZone + 8;
  static const double _barTop = _trackTop + (_trackZone - _barHeight) / 2;
  static const double _pillTop = _trackTop + _trackZone + 4;
  static const double _labelTop = _pillTop + _pillZone + 4;
  static const double _totalHeight = _labelTop + _labelZone;

  _ChestState _stateFor(int milestone) {
    if (current >= milestone) return _ChestState.opened;
    if (milestone == next) return _ChestState.next;
    return _ChestState.locked;
  }

  void _onChestTap(BuildContext context, WidgetRef ref, int milestone) {
    switch (_stateFor(milestone)) {
      case _ChestState.opened:
        // Mở lại dialog để xem — không claim thêm xu (xu đã nhận
        // tự động lúc đạt mốc).
        showDialog<void>(
          context: context,
          builder: (_) => StreakMilestoneDialog(days: milestone),
        );
      case _ChestState.next:
      case _ChestState.locked:
        ref.read(hapticServiceProvider).fire(HapticEvent.tap);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        double xFor(double fraction) => fraction * w;
        double clampLeft(double center, double width) =>
            (center - width / 2).clamp(0.0, (w - width).clamp(0.0, w));
        final flameX = xFor(streakFraction(current));
        return SizedBox(
          height: _totalHeight,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Thanh nền (phần chưa qua).
              Positioned(
                left: 0,
                right: 0,
                top: _barTop,
                height: _barHeight,
                child: Container(
                  decoration: BoxDecoration(
                    color: GameColors.seaLight.withOpacity(0.35),
                    borderRadius: BorderRadius.circular(_barHeight / 2),
                  ),
                ),
              ),
              // Phần đã qua.
              Positioned(
                left: 0,
                top: _barTop,
                height: _barHeight,
                width: flameX,
                child: Container(
                  decoration: BoxDecoration(
                    color: GameColors.accent,
                    borderRadius: BorderRadius.circular(_barHeight / 2),
                  ),
                ),
              ),
              // Chấm tròn tại mỗi mốc.
              for (final m in streakMilestones)
                Positioned(
                  left: xFor(milestoneFraction(m)) - 6,
                  top: _barTop + (_barHeight - 12) / 2,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: current >= m
                          ? GameColors.accent
                          : Colors.white,
                      border: Border.all(
                        color: current >= m
                            ? Colors.white
                            : GameColors.mystery,
                        width: 2,
                      ),
                    ),
                  ),
                ),
              // Ngọn lửa ở đầu tiến độ.
              Positioned(
                left: clampLeft(flameX, 26),
                top: _trackTop + (_trackZone - 26) / 2,
                child: Container(
                  width: 26,
                  height: 26,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white,
                    border:
                        Border.all(color: GameColors.accent, width: 2),
                  ),
                  child: const Icon(
                    Icons.local_fire_department,
                    size: 16,
                    color: GameColors.accent,
                  ),
                ),
              ),
              // Nhãn X/30 ngay dưới ngọn lửa.
              Positioned(
                left: clampLeft(flameX, 48),
                top: _pillTop,
                width: 48,
                height: _pillZone,
                child: Container(
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: GameColors.accent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${current.clamp(0, streakTrackDays)}/$streakTrackDays',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: GameColors.seaDeep,
                    ),
                  ),
                ),
              ),
              // Rương phía trên thanh (vẽ ngược để mốc đầu nằm trên
              // cùng khi 2 mốc gần nhau chạm nhau).
              for (final m in streakMilestones.reversed)
                Positioned(
                  left: clampLeft(xFor(milestoneFraction(m)), _chestSize),
                  top: 4,
                  width: _chestSize,
                  height: _chestSize,
                  child: _ChestNode(
                    milestone: m,
                    state: _stateFor(m),
                    onTap: () => _onChestTap(context, ref, m),
                  ),
                ),
              // Nhãn số ngày + tên rương phía dưới thanh.
              for (final m in streakMilestones)
                Positioned(
                  left: clampLeft(xFor(milestoneFraction(m)), _labelWidth),
                  top: _labelTop,
                  width: _labelWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '$m ngày',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: m == next
                              ? GameColors.seaDeep
                              : GameColors.ink,
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          streakChestName(m),
                          maxLines: 1,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: GameColors.mystery,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

/// Một rương trên đường mốc thưởng (vùng chạm 56dp).
class _ChestNode extends StatelessWidget {
  const _ChestNode({
    required this.milestone,
    required this.state,
    required this.onTap,
  });

  final int milestone;
  final _ChestState state;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final opened = state == _ChestState.opened;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          if (state == _ChestState.next)
            Positioned(
              left: (_RewardTrack._chestSize -
                      _RewardTrack._chestImageSize) /
                  2,
              top: (_RewardTrack._chestSize -
                      _RewardTrack._chestImageSize) /
                  2,
              width: _RewardTrack._chestImageSize,
              height: _RewardTrack._chestImageSize,
              child: Container(
                decoration: BoxDecoration(
                  color: GameColors.accent.withOpacity(0.22),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: GameColors.accent, width: 2),
                  boxShadow: [
                    BoxShadow(
                      color: GameColors.accent.withOpacity(0.45),
                      blurRadius: 10,
                      spreadRadius: 1,
                    ),
                  ],
                ),
              ),
            ),
          Opacity(
            opacity: state == _ChestState.locked ? 0.45 : 1.0,
            child: Center(
              child: GameImage(
                assetPath: streakChestAsset(milestone, open: opened),
                width: _RewardTrack._chestImageSize,
                height: _RewardTrack._chestImageSize,
                fallback: Icon(
                  opened ? Icons.lock_open : Icons.lock,
                  size: 36,
                  color: GameColors.accent,
                ),
              ),
            ),
          ),
          if (opened)
            Positioned(
              right: 2,
              top: 2,
              child: Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: GameColors.correct,
                ),
                child: const Icon(Icons.check, size: 12, color: Colors.white),
              ),
            ),
          if (state == _ChestState.locked)
            Positioned(
              right: 2,
              top: 2,
              child: Container(
                width: 18,
                height: 18,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: GameColors.mystery,
                ),
                child: const Icon(Icons.lock, size: 11, color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }
}
