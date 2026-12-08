// Thẻ ảnh đại diện trong cửa hàng (Đợt 4 — avatar hồ sơ).
// Widget thuần (nhận tham số) để test tràn, cùng mẫu với
// MapThemeCard/CompanionCard ở shop_decor_widgets.dart.

import 'package:flutter/material.dart';

import '../../services/avatar_logic.dart';
import '../../theme/game_theme.dart';
import '../../widgets/profile_avatar.dart';
import '../effects/coin_fly.dart';
import 'new_item_chip.dart';

/// Thẻ một ảnh đại diện: ảnh tròn (viền màu của bé đang chọn),
/// tên, giá/đã có/đang dùng. Avatar mặc định (giá 0) hiện
/// «Miễn phí» khi chưa dùng.
class AvatarCard extends StatelessWidget {
  const AvatarCard({
    super.key,
    required this.def,
    required this.owned,
    required this.active,
    required this.selected,
    required this.coins,
    required this.color,
    required this.onTap,
    this.isNew = false,
  });

  final AvatarDef def;

  /// Bé đã có avatar này (miễn phí hoặc đã mua).
  final bool owned;

  /// Avatar đang dùng của hồ sơ đang chọn.
  final bool active;

  /// Thẻ đang được chọn (thanh dưới hiện nút mua/dùng).
  final bool selected;

  final int coins;

  /// Màu viền riêng của bé đang chọn.
  final Color color;

  final VoidCallback onTap;

  /// Vật phẩm đợt cập nhật mới thêm (bé chưa xem qua).
  final bool isNew;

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
                  ProfileAvatar(
                    assetPath: def.asset,
                    color: color,
                    size: 44,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    def.name,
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
                  else if (def.isFree)
                    const Text('Miễn phí',
                        style: TextStyle(fontSize: 12, color: GameColors.ink))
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
                        Text('${def.price}',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: coins >= def.price
                                  ? GameColors.ink
                                  : Colors.grey,
                            )),
                      ],
                    ),
                ],
              ),
            ),
            // Nhãn «Mới» góc trên-trái như các thẻ khác (phương
            // án C), không đè hàng giá ở đáy thẻ.
            if (isNew)
              const Positioned(
                left: -4,
                top: -4,
                child: NewItemChip(),
              ),
          ],
        ),
      ),
    );
  }
}
