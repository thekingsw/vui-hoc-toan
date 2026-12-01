import 'package:flutter/material.dart';

import '../game/effects/coin_fly.dart';
import '../theme/game_theme.dart';
import '../utils/format.dart';
import 'profile_avatar.dart';

/// HUD màn hình chính (F0 §2.1): CHỈ trạng thái — tối đa 3 chip +
/// 1 nút «Thêm». Widget thuần (nhận tham số) để test tràn được.
///
/// Avatar hồ sơ (Đợt 4): viên thuốc avatar + tên bé ở đầu HUD để
/// biết đang là phiên của bé nào; chạm vào mở bảng «Đổi bé».
/// Không phải chip trạng thái nên không tính vào trần 3 chip —
/// 3 chip sao/xu/chuỗi + nút «Thêm» giữ nguyên, tên bé thu gọn
/// bằng ellipsis để không tràn ở màn hẹp.
class HomeHud extends StatelessWidget {
  const HomeHud({
    super.key,
    required this.stars,
    required this.coins,
    required this.streakDays,
    required this.streakActiveToday,
    required this.menuDot,
    this.streakDot = false,
    this.onStreakTap,
    this.onCoinsTap,
    required this.onMenuTap,
    this.avatarAsset,
    this.profileName,
    this.profileColor,
    this.onAvatarTap,
  });

  final int stars;
  final int coins;
  final int streakDays;
  final bool streakActiveToday;
  final bool menuDot;
  final bool streakDot;
  final VoidCallback? onStreakTap;
  final VoidCallback? onCoinsTap;
  final VoidCallback onMenuTap;

  /// Ảnh avatar của hồ sơ đang chọn (null = không hiện avatar).
  final String? avatarAsset;

  /// Tên bé đang chơi, hiện cạnh avatar.
  final String? profileName;

  /// Màu viền riêng của bé (profileColor).
  final Color? profileColor;

  /// Chạm avatar/tên bé — mở bảng «Đổi bé».
  final VoidCallback? onAvatarTap;

  /// Chiều cao dải nền mờ (chưa gồm safeTop).
  static const double barHeight = 56;

  @override
  Widget build(BuildContext context) {
    final safeTop = MediaQuery.of(context).padding.top;
    return Container(
      height: safeTop + barHeight,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            GameColors.seaDeep.withOpacity(0.85),
            GameColors.seaDeep.withOpacity(0.0),
          ],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, safeTop + 8, 12, 8),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final narrow = constraints.maxWidth < 340;
            return Row(
              children: [
                if (avatarAsset != null) ...[
                  _avatarPill(),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: _chip(
                          icon: const Icon(Icons.star,
                              color: Color(0xFFFFCA28), size: 22),
                          label: compactNumber(stars),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: _chip(
                          icon: const CoinWidget(size: 20),
                          label: compactNumber(coins),
                          onTap: onCoinsTap,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: _streakChip(narrow: narrow),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _menuButton(),
              ],
            );
          },
        ),
      ),
    );
  }

  /// Viên thuốc avatar + tên bé ở đầu HUD (Đợt 4). Tên thu gọn
  /// tối đa ~72 dp bằng ellipsis để 3 chip vẫn đủ chỗ ở màn hẹp.
  Widget _avatarPill() {
    final pill = Container(
      height: 40,
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ProfileAvatar(
            assetPath: avatarAsset!,
            color: profileColor ?? GameColors.seaDeep,
            size: 30,
          ),
          const SizedBox(width: 6),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 72),
            child: Text(
              profileName ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontFamily: 'Baloo2',
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: GameColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
    if (onAvatarTap == null) return pill;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onAvatarTap,
      child: pill,
    );
  }

  Widget _chip({required Widget icon, required String label, VoidCallback? onTap}) {
    // FittedBox quanh cả hàng: khi HUD chật (có viên thuốc avatar
    // ở đầu), cả chip (icon + số) thu nhỏ đều thay vì tràn — ở
    // màn rộng không co nên giữ nguyên diện mạo cũ.
    final chip = Container(
      height: 40,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.92),
        borderRadius: BorderRadius.circular(20),
      ),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            icon,
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                fontFamily: 'Baloo2',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: GameColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
    if (onTap == null) return chip;
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: chip,
    );
  }

  Widget _streakChip({required bool narrow}) {
    final label = streakDays == 0
        ? 'Bắt đầu nào!'
        : (narrow ? '🔥 $streakDays' : '🔥 $streakDays ngày');
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: streakActiveToday
              ? GameColors.accent
              : GameColors.mystery.withOpacity(0.55),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: onStreakTap,
            child: Container(
              height: 40,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              alignment: Alignment.center,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  label,
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
        if (streakDot)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }

  Widget _menuButton() {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: Colors.white.withOpacity(0.92),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onMenuTap,
            child: const SizedBox(
              width: 44,
              height: 44,
              child: Icon(Icons.more_horiz, color: GameColors.ink, size: 26),
            ),
          ),
        ),
        if (menuDot)
          Positioned(
            right: -1,
            top: -1,
            child: Container(
              width: 10,
              height: 10,
              decoration: const BoxDecoration(
                color: Colors.red,
                shape: BoxShape.circle,
              ),
            ),
          ),
      ],
    );
  }
}
