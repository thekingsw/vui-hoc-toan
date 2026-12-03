// Kích thước điểm dừng trên cảnh đảo + tính đệm dưới cho khung cuộn.
//
// Điểm dừng (node) vẽ theo chiều dọc: [mũi tên gợi ý] + huy hiệu +
// nhãn «Bài N». Đệm dưới của khung cuộn chỉ cần đúng phần nhãn của
// điểm dừng thấp nhất vượt quá đáy tranh (sceneHeight) + một khoảng
// thở nhỏ — đệm thừa sẽ lộ một đoạn biển phẳng dài khi cuộn hết.

/// Cạnh huy hiệu điểm dừng (dp).
const double islandNodeSize = 72;

/// Chiều cao mũi tên «đang gợi ý» vẽ trên huy hiệu (dp).
const double islandSuggestedArrowHeight = 22;

/// Chiều cao nhãn «Bài N» dưới huy hiệu, gồm margin + padding (dp).
/// Đo thật ở cỡ chữ mặc định ≈ 27dp, làm tròn lên để còn dư khi
/// người dùng phóng chữ hệ thống.
const double islandNamePlateHeight = 30;

/// Khoảng thở dưới nhãn thấp nhất khi cuộn hết (dp).
const double islandBottomPadMargin = 12;

/// Đáy của một điểm dừng tại [y] (tọa độ chuẩn hóa theo sceneHeight).
double islandNodeBottom({
  required double y,
  required bool suggested,
  required double sceneHeight,
}) {
  return y * sceneHeight -
      islandNodeSize / 2 +
      (suggested ? islandSuggestedArrowHeight : 0) +
      islandNodeSize +
      islandNamePlateHeight;
}

/// Đệm dưới khung cuộn màn đảo: phần điểm dừng thấp nhất vượt quá
/// đáy tranh (nếu có) + [islandBottomPadMargin].
double islandBottomPad({
  required List<double> nodeYs,
  required int suggestedIndex,
  required double sceneHeight,
}) {
  var maxBottom = 0.0;
  for (var i = 0; i < nodeYs.length; i++) {
    final bottom = islandNodeBottom(
      y: nodeYs[i],
      suggested: i == suggestedIndex,
      sceneHeight: sceneHeight,
    );
    if (bottom > maxBottom) maxBottom = bottom;
  }
  final overflow = maxBottom - sceneHeight;
  return (overflow > 0 ? overflow : 0) + islandBottomPadMargin;
}
