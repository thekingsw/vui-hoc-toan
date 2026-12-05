import 'package:flutter/material.dart';

import '../../theme/game_theme.dart';
import '../game_image.dart';

/// Widget thuần cho mini game «Châu rơi Noel» (giỏ quà đáp án, quả
/// châu mang phép tính). Tách riêng để test tràn layout (luật F0).

/// Trạng thái hiển thị của một giỏ quà đáp án.
enum NoelBasketState { normal, correctFlash, wrongFlash }

/// Một giỏ quà mang số đáp án: hộp quà + ruy băng, cao ≥ 56 dp
/// (DESIGN: nút bấm cho trẻ tối thiểu 56 dp), số Baloo2 to rõ.
/// [state] đổi màu viền/nền khi chạm đúng (correct) hoặc chạm sai
/// (wrongSoft — cam mềm, không đỏ gắt).
class NoelAnswerBasket extends StatelessWidget {
  const NoelAnswerBasket({
    super.key,
    required this.label,
    required this.onTap,
    this.state = NoelBasketState.normal,
  });

  final String label;
  final VoidCallback? onTap;
  final NoelBasketState state;

  @override
  Widget build(BuildContext context) {
    final (Color box, Color ribbon, Color border) = switch (state) {
      NoelBasketState.correctFlash => (
          GameColors.correct,
          GameColors.sand,
          GameColors.correct
        ),
      NoelBasketState.wrongFlash => (
          GameColors.wrongSoft,
          GameColors.sand,
          GameColors.wrongSoft
        ),
      NoelBasketState.normal => (
          const Color(0xFF2E7D32),
          const Color(0xFFFFC107),
          const Color(0xFF1B5E20)
        ),
    };
    return Semantics(
      button: true,
      label: 'Đáp án $label',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            height: 64,
            decoration: BoxDecoration(
              color: box,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: border, width: 2.5),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Ruy băng dọc + ngang của hộp quà.
                Positioned.fill(
                  child: Center(
                    child: Container(width: 10, color: ribbon),
                  ),
                ),
                Positioned.fill(
                  child: Center(
                    child: Container(height: 10, color: ribbon),
                  ),
                ),
                // Số đáp án trên nền tròn trắng để đọc rõ trên mọi màu hộp.
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: Colors.white,
                    shape: BoxShape.circle,
                  ),
                  alignment: Alignment.center,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontFamily: 'Baloo2',
                        fontWeight: FontWeight.w800,
                        fontSize: 24,
                        color: GameColors.ink,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Quả châu mang phép tính: ảnh châu (đỏ/vàng/xanh) + chữ phép tính
/// trắng viền ink trên thân châu (như FishNumber của Câu cá số).
class NoelOrnament extends StatelessWidget {
  const NoelOrnament({
    super.key,
    required this.label,
    required this.assetPath,
    this.size = 116,
  });

  final String label;
  final String assetPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          GameImage(
            assetPath: assetPath,
            width: size,
            height: size,
            fallback: Icon(Icons.circle,
                size: size * 0.9, color: GameColors.accent),
          ),
          // Chữ nằm ở nửa dưới thân châu (tránh móc treo phía trên).
          Positioned(
            left: size * 0.08,
            right: size * 0.08,
            top: size * 0.42,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                style: TextStyle(
                  fontFamily: 'Baloo2',
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.19,
                  color: Colors.white,
                  shadows: const [
                    Shadow(color: GameColors.ink, offset: Offset(1.5, 0)),
                    Shadow(color: GameColors.ink, offset: Offset(-1.5, 0)),
                    Shadow(color: GameColors.ink, offset: Offset(0, 1.5)),
                    Shadow(color: GameColors.ink, offset: Offset(0, -1.5)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Quả châu nhỏ đã treo lên cây (dấu hiệu tiến bộ trong lượt chơi).
class NoelHungOrnament extends StatelessWidget {
  const NoelHungOrnament({super.key, required this.assetPath, this.size = 30});

  final String assetPath;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GameImage(
      assetPath: assetPath,
      width: size,
      height: size,
      fallback:
          Icon(Icons.circle, size: size, color: GameColors.accent),
    );
  }
}
