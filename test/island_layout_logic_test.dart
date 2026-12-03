import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/scene/island_layout_logic.dart';

void main() {
  group('islandNodeBottom', () {
    test('điểm dừng thường: đáy = y×H − nửa huy hiệu + huy hiệu + nhãn',
        () {
      // H = 780, y = 0,93 → 725,4 − 36 + 72 + 30 = 791,4
      expect(
        islandNodeBottom(y: 0.93, suggested: false, sceneHeight: 780),
        closeTo(791.4, 0.01),
      );
    });

    test('điểm gợi ý cộng thêm chiều cao mũi tên', () {
      expect(
        islandNodeBottom(y: 0.93, suggested: true, sceneHeight: 780),
        closeTo(791.4 + islandSuggestedArrowHeight, 0.01),
      );
    });
  });

  group('islandBottomPad', () {
    test('đảo 3.1 ở bề rộng 360 (H≈780): đệm ≈ 45, không còn 140', () {
      const ys = [0.93, 0.798, 0.667, 0.535, 0.403, 0.272, 0.14];
      final pad = islandBottomPad(
        nodeYs: ys,
        suggestedIndex: 0,
        sceneHeight: 360 * 2.1667,
      );
      // Đáy Bài 1 (gợi ý) ≈ 813,4 → vượt 33,4 + thở 12 ≈ 45,4
      expect(pad, closeTo(45.4, 0.5));
      expect(pad, lessThan(60));
    });

    test('nhãn nằm gọn trong tranh thì chỉ còn khoảng thở', () {
      // H lớn (màn rộng) → điểm dừng thấp nhất không vượt đáy tranh.
      final pad = islandBottomPad(
        nodeYs: const [0.93, 0.5, 0.14],
        suggestedIndex: 0,
        sceneHeight: 1600,
      );
      expect(pad, islandBottomPadMargin);
    });

    test('không có điểm dừng nào → chỉ khoảng thở', () {
      expect(
        islandBottomPad(
            nodeYs: const [], suggestedIndex: -1, sceneHeight: 780),
        islandBottomPadMargin,
      );
    });

    test('điểm gợi ý không phải điểm thấp nhất thì không cộng mũi tên '
        'cho điểm thấp nhất', () {
      const ys = [0.93, 0.14];
      final padLow = islandBottomPad(
          nodeYs: ys, suggestedIndex: 0, sceneHeight: 780);
      final padHigh = islandBottomPad(
          nodeYs: ys, suggestedIndex: 1, sceneHeight: 780);
      expect(padLow - padHigh, islandSuggestedArrowHeight);
    });

    test('màn hẹp 320: đệm lớn hơn màn 360 (tranh thấp hơn)', () {
      const ys = [0.93, 0.14];
      final pad320 = islandBottomPad(
          nodeYs: ys, suggestedIndex: 0, sceneHeight: 320 * 2.1667);
      final pad360 = islandBottomPad(
          nodeYs: ys, suggestedIndex: 0, sceneHeight: 360 * 2.1667);
      expect(pad320, greaterThan(pad360));
    });
  });
}
