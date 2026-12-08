// Thẻ chủ đề bản đồ + thẻ bạn đồng hành trong cửa hàng
// (F7 mục 7C.4–7C.5). Widget thuần (nhận tham số) để test tràn.

import 'package:flutter/material.dart';

import '../../theme/game_theme.dart';
import '../effects/coin_fly.dart';
import '../game_image.dart';
import '../map/companion_logic.dart';
import '../map/map_theme_logic.dart';
import '../map/map_theme_painter.dart';
import 'new_item_chip.dart';

/// Thẻ một chủ đề bản đồ: ảnh xem trước gradient, tên, giá/đã có/
/// đang dùng. Chưa sở hữu thì có nút «Xem thử» ở góc thẻ.
class MapThemeCard extends StatelessWidget {
  const MapThemeCard({
    super.key,
    required this.theme,
    required this.owned,
    required this.active,
    required this.selected,
    required this.coins,
    required this.onTap,
    this.onTrialTap,
    this.isNew = false,
    this.isEvent = false,
  });

  final MapTheme theme;
  final bool owned;
  final bool active;
  final bool selected;
  final int coins;
  final VoidCallback onTap;

  /// Xem thử trên bản đồ thật (chỉ khi chưa sở hữu).
  final VoidCallback? onTrialTap;

  /// Vật phẩm đợt cập nhật mới thêm (bé chưa xem qua).
  final bool isNew;

  /// Vật phẩm event (hiện nhãn «Noel» ở góc thẻ).
  final bool isEvent;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: GameColors.fog,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? GameColors.accent : Colors.grey.shade300,
            width: selected ? 3 : 1,
          ),
        ),
        padding: const EdgeInsets.all(8),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  SizedBox(
                    width: 56,
                    height: 44,
                    child: MapThemePreview(themeId: theme.id),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    theme.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 4),
                  if (active)
                    const Text('Đang dùng',
                        style: TextStyle(
                            fontSize: 12,
                            color: GameColors.correct,
                            fontWeight: FontWeight.bold))
                  else if (owned)
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle,
                            size: 16, color: GameColors.correct),
                        SizedBox(width: 3),
                        Text('Đã có', style: TextStyle(fontSize: 12)),
                      ],
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CoinWidget(size: 14),
                        const SizedBox(width: 3),
                        Text('${theme.price}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: coins >= theme.price
                                  ? GameColors.ink
                                  : Colors.grey,
                            )),
                      ],
                    ),
                ],
              ),
            ),
            if (onTrialTap != null)
              Positioned(
                right: -6,
                top: -6,
                child: IconButton(
                  onPressed: onTrialTap,
                  icon: const Icon(
                    Icons.visibility,
                    size: 24,
                    color: GameColors.seaDeep,
                  ),
                  tooltip: 'Xem thử',
                ),
              ),
            // Nhãn xếp dọc góc trên-trái như thẻ món thường:
            // «Mới» trên cùng, «Noel» ngay dưới nếu có cả hai.
            if (isNew)
              const Positioned(
                left: -4,
                top: -4,
                child: NewItemChip(),
              ),
            if (isEvent)
              Positioned(
                left: -4,
                top: isNew ? 22 : -4,
                child: const EventItemChip(),
              ),
          ],
        ),
      ),
    );
  }
}

/// Thẻ một bạn đồng hành: ảnh bạn, tên, sao cấp, giá cấp kế/đang
/// đi theo. Chưa có bạn thì có nút «Xem thử» ở góc thẻ.
class CompanionCard extends StatelessWidget {
  const CompanionCard({
    super.key,
    required this.companion,
    required this.level,
    required this.active,
    required this.selected,
    required this.coins,
    required this.onTap,
    this.onTrialTap,
    this.isNew = false,
    this.isEvent = false,
  });

  final Companion companion;
  final int level;
  final bool active;
  final bool selected;
  final int coins;
  final VoidCallback onTap;

  /// Xem thử trên bản đồ thật (chỉ khi chưa có bạn, cấp 0).
  final VoidCallback? onTrialTap;

  /// Vật phẩm đợt cập nhật mới thêm (bé chưa xem qua).
  final bool isNew;

  /// Vật phẩm event (hiện nhãn «Noel» ở góc thẻ).
  final bool isEvent;

  @override
  Widget build(BuildContext context) {
    final price = nextCompanionPrice(companion, level);
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: GameColors.fog,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? GameColors.accent : Colors.grey.shade300,
            width: selected ? 3 : 1,
          ),
        ),
        padding: const EdgeInsets.all(8),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  GameImage(
                    // Ảnh theo cấp hiện tại (cấp 0 = ảnh gốc cấp 1).
                    assetPath: companion.assetForLevel(level),
                    width: 56,
                    height: 44,
                    fallback: const Icon(Icons.pets,
                        size: 40, color: GameColors.seaDeep),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    companion.name,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w600),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < companion.maxLevel; i++)
                        Icon(
                          i < level ? Icons.star : Icons.star_border,
                          size: 16,
                          color: i < level
                              ? GameColors.accent
                              : GameColors.mystery,
                        ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  if (active)
                    const Text('Đang đi theo',
                        style: TextStyle(
                            fontSize: 12,
                            color: GameColors.correct,
                            fontWeight: FontWeight.bold))
                  else if (price == null)
                    const Text('Cấp cao nhất',
                        style:
                            TextStyle(fontSize: 12, color: GameColors.mystery))
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const CoinWidget(size: 14),
                        const SizedBox(width: 3),
                        Text('$price',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color:
                                  coins >= price ? GameColors.ink : Colors.grey,
                            )),
                      ],
                    ),
                ],
              ),
            ),
            if (onTrialTap != null)
              Positioned(
                right: -6,
                top: -6,
                child: IconButton(
                  onPressed: onTrialTap,
                  icon: const Icon(
                    Icons.visibility,
                    size: 24,
                    color: GameColors.seaDeep,
                  ),
                  tooltip: 'Xem thử',
                ),
              ),
            // Nhãn xếp dọc góc trên-trái như thẻ món thường:
            // «Mới» trên cùng, «Noel» ngay dưới nếu có cả hai.
            if (isNew)
              const Positioned(
                left: -4,
                top: -4,
                child: NewItemChip(),
              ),
            if (isEvent)
              Positioned(
                left: -4,
                top: isNew ? 22 : -4,
                child: const EventItemChip(),
              ),
          ],
        ),
      ),
    );
  }
}
