import 'dart:math' as math;
import 'dart:ui' show Offset, Size;

/// Logic thuần cho hoạt hình linh vật đi bộ trên cảnh đảo.
///
/// Khi điểm đích đổi, linh vật không trượt thẳng như ảnh kéo mà đi bộ:
/// thời gian tỉ lệ khoảng cách, nhấp nhô dọc theo nhịp bước, nghiêng
/// nhẹ qua lại và lật mặt theo chiều di chuyển ngang. Hàm ở đây chỉ
/// tính số — widget (island_screen) chạy đồng hồ và vẽ.

/// Thời gian đi bộ (giây) theo khoảng cách từ [from] tới [to] trong
/// khung cảnh [sceneSize]: gần nhất 0,6 s, xa nhất 1,2 s.
double walkDurationSeconds(Offset from, Offset to, Size sceneSize) {
  final dist = (to - from).distance;
  final ref = sceneSize.height > 0 ? sceneSize.height : 1.0;
  final t = (dist / ref).clamp(0.0, 1.0);
  return 0.6 + 0.6 * t;
}

/// Số bước chân trong một lượt đi: khoảng 3 bước mỗi giây, tối thiểu 2.
int walkSteps(double durationSeconds) =>
    math.max(2, (durationSeconds * 3).round());

/// Độ nhấp nhô dọc theo tiến trình [u] ∈ [0,1] với [steps] bước:
/// trả hệ số theo cỡ linh vật (0 ở hai đầu, âm = nhấc lên giữa bước),
/// biên độ tối đa 0,12 cỡ linh vật.
double walkBobFactor(double u, int steps) {
  if (u <= 0 || u >= 1) return 0;
  return -0.12 * math.sin(u * steps * math.pi).abs();
}

/// Góc nghiêng nhẹ (radian) theo tiến trình [u]: lắc qua lại theo
/// nhịp bước, biên độ 0,07 rad (~4°), về 0 ở hai đầu.
double walkTiltRadians(double u, int steps) {
  if (u <= 0 || u >= 1) return 0;
  return 0.07 * math.sin(u * steps * 2 * math.pi);
}

/// Linh vật có cần lật mặt sang trái không: đích nằm bên trái điểm đi.
bool walkFacesLeft(Offset from, Offset to) => to.dx < from.dx;
