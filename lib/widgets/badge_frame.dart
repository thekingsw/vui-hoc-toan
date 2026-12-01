import 'package:flutter/material.dart';

import '../theme/game_theme.dart';

/// Map tên icon trong skills.json/badges.json → Material Icon.
IconData badgeIconData(String name) {
  switch (name) {
    case 'numbers':
      return Icons.numbers;
    case 'pie_chart':
      return Icons.pie_chart;
    case 'pin':
      return Icons.pin;
    case 'calculate':
      return Icons.calculate;
    case 'straighten':
      return Icons.straighten;
    case 'square_foot':
      return Icons.square_foot;
    case 'architecture':
      return Icons.architecture;
    case 'menu_book':
      return Icons.menu_book;
    case 'percent':
      return Icons.percent;
    case 'view_in_ar':
      return Icons.view_in_ar;
    case 'schedule':
      return Icons.schedule;
    case 'bar_chart':
      return Icons.bar_chart;
    case 'favorite':
      return Icons.favorite;
    case 'psychology':
      return Icons.psychology;
    case 'local_fire_department':
      return Icons.local_fire_department;
    case 'savings':
      return Icons.savings;
    case 'construction':
      return Icons.construction;
    case 'star':
    default:
      return Icons.star;
  }
}

const tierColors = <int, Color>{
  1: Color(0xFFCD7F32),
  2: Color(0xFFC0C0C0),
  3: Color(0xFFFFC107),
};

/// Khung huy hiệu (DESIGN F4.2): badge_frame.webp phủ màu bậc,
/// icon kỹ năng ở giữa. Chưa đạt: xám + dấu ?.
class BadgeFrame extends StatelessWidget {
  const BadgeFrame({
    super.key,
    required this.icon,
    required this.tier,
    required this.earned,
    this.size = 88,
  });

  final String icon;

  /// 1/2/3 cho huy hiệu kỹ năng; 0 cho huy hiệu hành trình (khung seaDeep).
  final int tier;
  final bool earned;
  final double size;

  @override
  Widget build(BuildContext context) {
    final Color frameColor;
    if (!earned) {
      frameColor = GameColors.mystery;
    } else if (tier > 0) {
      frameColor = tierColors[tier]!;
    } else {
      frameColor = GameColors.seaDeep;
    }
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          ColorFiltered(
            colorFilter: ColorFilter.mode(frameColor, BlendMode.modulate),
            child: Opacity(
              opacity: earned ? 1 : 0.4,
              child: Image.asset(
                'assets/images/ui/badge_frame.webp',
                width: size,
                height: size,
                fit: BoxFit.contain,
              ),
            ),
          ),
          Icon(
            earned ? badgeIconData(icon) : Icons.question_mark,
            size: size * 0.45,
            color: earned
                ? (tier == 0 ? GameColors.accent : Colors.white)
                : GameColors.mystery,
            shadows: const [
              Shadow(color: Colors.black26, blurRadius: 2, offset: Offset(0, 1)),
            ],
          ),
        ],
      ),
    );
  }
}
