import 'dart:math' as math;

/// Logic thuần cho xe tuần lộc bay qua bản đồ theo event: chu kỳ
/// bay 25–35 giây một lần, hướng bay xen kẽ trái→phải / phải→trái,
/// mỗi lượt bay kéo dài ~6 giây. Không đụng Flutter/DB.

/// Khoảng chờ tối thiểu/tối đa (giây) giữa hai lượt bay.
const int reindeerMinDelaySeconds = 25;
const int reindeerMaxDelaySeconds = 35;

/// Thời gian một lượt bay ngang màn hình (giây).
const int reindeerFlightSeconds = 6;

/// Khoảng chờ tới lượt bay kế tiếp: ngẫu nhiên đều trong
/// [reindeerMinDelaySeconds, reindeerMaxDelaySeconds].
int reindeerNextDelaySeconds(math.Random rng) =>
    reindeerMinDelaySeconds +
    rng.nextInt(reindeerMaxDelaySeconds - reindeerMinDelaySeconds + 1);

/// Hướng bay của lượt thứ [flightIndex] (bắt đầu từ 0): lượt chẵn
/// bay trái→phải (true), lượt lẻ bay phải→trái (false) — xen kẽ
/// để xe không bay cùng một chiều mãi.
bool reindeerFliesRight(int flightIndex) => flightIndex.isEven;

/// Vị trí ngang (tỉ lệ 0..1 của bề rộng vùng bay, tính theo tâm xe)
/// tại tiến trình [u] của lượt bay: bắt đầu ngoài mép trái (-0,2)
/// kết thúc ngoài mép phải (1,2) khi bay sang phải, ngược lại khi
/// bay sang trái.
double reindeerXFraction(double u, {required bool fliesRight}) {
  final t = u.clamp(0.0, 1.0);
  return fliesRight ? -0.2 + 1.4 * t : 1.2 - 1.4 * t;
}

/// Độ mờ của vệt sao tại điểm cách xe [behind] phần tiến trình
/// (0 = ngay sau xe): mờ dần về 0 sau 0,25 tiến trình.
double reindeerTrailOpacity(double behind) {
  if (behind <= 0) return 0.8;
  if (behind >= 0.25) return 0;
  return 0.8 * (1 - behind / 0.25);
}
