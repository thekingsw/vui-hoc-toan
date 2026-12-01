import 'package:flutter/material.dart';

import '../game/game_image.dart';
import '../theme/game_theme.dart';

/// Avatar tròn của một hồ sơ bé: ảnh avatar cắt tròn, viền màu
/// riêng theo từng bé ([color] từ `profileColor(profileId)`).
/// Widget thuần (nhận tham số) để test tràn được; dùng ở HUD
/// trang chính, bảng «Đổi bé» và thẻ cửa hàng.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.assetPath,
    required this.color,
    this.size = 44,
  });

  /// Đường dẫn ảnh avatar (vd assets/images/avatars/avatar_fox_boy.webp).
  final String assetPath;

  /// Màu viền riêng của bé.
  final Color color;

  /// Đường kính vòng tròn (dp).
  final double size;

  @override
  Widget build(BuildContext context) {
    final borderWidth = (size * 0.07).clamp(2.0, 4.0);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: Colors.white,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: borderWidth),
      ),
      child: ClipOval(
        child: GameImage(
          assetPath: assetPath,
          width: size,
          height: size,
          fit: BoxFit.cover,
          fallback: Icon(
            Icons.face,
            color: GameColors.ink,
            size: size * 0.6,
          ),
        ),
      ),
    );
  }
}
