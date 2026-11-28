import 'package:flutter/material.dart';

import '../theme/game_theme.dart';

enum DockSlot { map, quests, shop, play, more }

/// Dock dưới cùng màn hình chính (F0 §2.2): tối đa 5 ô đều nhau,
/// biểu tượng 28 dp + nhãn một dòng. Widget thuần để test tràn.
class HomeDock extends StatelessWidget {
  const HomeDock({
    super.key,
    required this.dots,
    required this.onSelect,
    this.visibleSlots = DockSlot.values,
    this.selected = DockSlot.map,
  });

  final Map<DockSlot, bool> dots;
  final ValueChanged<DockSlot> onSelect;
  final List<DockSlot> visibleSlots;
  final DockSlot selected;

  /// Chiều cao dock (chưa gồm safeBottom).
  static const double barHeight = 64;

  static const _labels = {
    DockSlot.map: 'Bản đồ',
    DockSlot.quests: 'Nhiệm vụ',
    DockSlot.shop: 'Cửa hàng',
    DockSlot.play: 'Sân chơi',
    DockSlot.more: 'Thêm',
  };

  static const _icons = {
    DockSlot.map: Icons.map,
    DockSlot.quests: Icons.flag,
    DockSlot.shop: Icons.storefront,
    DockSlot.play: Icons.sports_esports,
    DockSlot.more: Icons.more_horiz,
  };

  @override
  Widget build(BuildContext context) {
    final safeBottom = MediaQuery.of(context).padding.bottom;
    return Container(
      height: barHeight + safeBottom,
      padding: EdgeInsets.only(bottom: safeBottom),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.94),
        borderRadius:
            const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: GameColors.seaDeep.withOpacity(0.18),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        child: Row(
          children: [
            for (final slot in visibleSlots)
              Expanded(child: _slot(slot)),
          ],
        ),
      ),
    );
  }

  Widget _slot(DockSlot slot) {
    final isSelected = slot == selected;
    final hasDot = dots[slot] ?? false;
    return InkWell(
      onTap: () => onSelect(slot),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                width: 40,
                height: 32,
                decoration: BoxDecoration(
                  color: isSelected ? GameColors.seaLight : null,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Icon(
                  _icons[slot],
                  size: 28,
                  color: isSelected ? GameColors.seaDeep : GameColors.ink,
                ),
              ),
              if (hasDot)
                Positioned(
                  right: -2,
                  top: -2,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            _labels[slot]!,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w800,
              color: isSelected ? GameColors.seaDeep : GameColors.ink,
            ),
          ),
        ],
      ),
    );
  }
}
