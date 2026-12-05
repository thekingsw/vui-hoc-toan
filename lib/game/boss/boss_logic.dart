import 'dart:math' as math;

import '../../services/scoring.dart';

/// Logic thuần cho boss thanh máu (F5, SPEC/DESIGN mục F5).
/// Không phụ thuộc widget — test độc lập ở test/boss_logic_test.dart.

/// Số khúc máu còn lại sau [hits] cú trúng trên tổng [total] khúc.
/// Kẹp trong [0, total] để dữ liệu lạ không làm vỡ giao diện.
int hpSegmentsLeft(int hits, int total) {
  if (total <= 0) return 0;
  final left = total - hits;
  if (left < 0) return 0;
  if (left > total) return total;
  return left;
}

/// Các mốc trúng (số câu đúng) đạt sao 1/2/3 theo đúng `starsFor`
/// (tỉ lệ 0,6 / 0,8 / 0,9). Với total = 10 → [6, 8, 9].
/// Tính bằng cách quét số câu đúng tăng dần và hỏi `starsFor`,
/// nên luôn khớp tuyệt đối với cách tính sao hiện tại.
List<int> starMarkers(int total) {
  if (total <= 0) return const [];
  final markers = <int>[];
  for (var tier = 1; tier <= 3; tier++) {
    for (var hits = 0; hits <= total; hits++) {
      if (starsFor(hits, total: total) >= tier) {
        markers.add(hits);
        break;
      }
    }
  }
  return markers;
}

/// Số sao đã đạt được ứng với [hits] cú trúng (0–3), dùng để bật sáng
/// vạch sao trên thanh máu. Khớp `starsFor`.
int starsReached(int hits, int total) => starsFor(hits, total: total);

/// Các mốc máu còn lại có rương thưởng trên thanh máu: còn nửa máu,
/// còn 3/10 máu, hạ gục (0). Với total = 10 → [5, 3, 0].
/// total không hợp lệ trả danh sách rỗng.
List<int> bossRewardRemainingMarks(int total) {
  if (total <= 0) return const [];
  return [total ~/ 2, (total * 3) ~/ 10, 0];
}

/// Tổng xu tích lũy của từng mốc rương (theo thứ tự
/// [bossRewardRemainingMarks]): mốc 1 = 30, mốc 2 = 60, mốc 3 = 100.
/// Đánh lại boss chỉ nhận phần chênh — tổng trọn đời mỗi đảo ≤ 100.
const List<int> bossRewardTierCoins = [30, 60, 100];

/// Trạng thái đạt của từng mốc rương ứng với [hits] cú trúng:
/// mốc đạt khi máu còn lại đã xuống tới (≤) mốc đó.
List<bool> bossRewardReached(int hits, int total) {
  final marks = bossRewardRemainingMarks(total);
  if (marks.isEmpty) return const [];
  final remaining = hpSegmentsLeft(hits, total);
  return [for (final mark in marks) remaining <= mark];
}

/// Tổng xu boss tích lũy theo máu đã đánh ([hits] câu đúng):
/// chạm mốc còn nửa máu → 30, còn 3/10 → 60, hạ gục → 100,
/// chưa chạm mốc nào → 0. Với total = 10: 5 trúng → 30, 7 → 60,
/// 10 → 100.
int bossRewardFor(int hits, int total) {
  final reached = bossRewardReached(hits, total);
  var coins = 0;
  for (var i = 0; i < reached.length; i++) {
    if (reached[i]) coins = bossRewardTierCoins[i];
  }
  return coins;
}

/// Chỉ số khúc máu (0 = trái nhất) mà rương của mốc [remainingMark]
/// đứng phía trên: khúc phải nhất còn máu khi vừa chạm mốc;
/// mốc hạ gục (0) đứng trên khúc trái nhất.
int bossChestSegmentIndex(int remainingMark, int total) {
  if (total <= 0) return 0;
  final idx = remainingMark > 0 ? remainingMark - 1 : 0;
  return idx.clamp(0, total - 1);
}

/// Boss vào pha 2 khi máu còn ≤ một nửa (với total = 10: còn ≤ 5
/// khúc). Chưa trúng đòn nào thì chưa phải pha 2.
bool isPhase2(int hits, int total) {
  if (total <= 0 || hits <= 0) return false;
  return hpSegmentsLeft(hits, total) * 2 <= total;
}

/// Góc xoay màu thêm khi boss ở pha 2: cộng 140° so với màu gốc
/// của đảo để ngả đỏ/tối hơn («Boss nổi giận!»).
double phase2Hue(double hue) => hue + 140;

/// Câu cuối cùng của lượt Thử thách là câu quyết định
/// (viền vàng + pháo hoa lớn khi đúng).
bool isFinalQuestion(int index, int total) => total > 0 && index == total - 1;

/// Lời linh vật khi boss gục, theo số câu đúng (DESIGN F5.4).
/// Trả về null khi chưa đủ 6 đúng (boss chưa gục).
String? bossPraiseFor(int hits) {
  if (hits >= 9) return 'Hoàn hảo! Nó không thể chạm vào con!';
  if (hits == 8) return 'Giỏi quá, thêm chút nữa là ba sao!';
  if (hits >= 6) return 'Con hạ được nó rồi!';
  return null;
}

/// Ma trận xoay màu (hue rotation) cho `ColorFilter.matrix` —
/// 12 đảo dùng chung 3 sprite, mỗi đảo xoay màu một góc khác nhau
/// (DESIGN F5.5: đảo 1 giữ nguyên, đảo 2 +40°, đảo 3 +80°…).
/// Góc tính bằng độ; 0° trả ma trận đơn vị.
List<double> hueMatrix(double degrees) {
  final rad = degrees * math.pi / 180;
  final c = math.cos(rad);
  final s = math.sin(rad);
  return <double>[
    0.213 + c * 0.787 - s * 0.213,
    0.715 - c * 0.715 - s * 0.715,
    0.072 - c * 0.072 + s * 0.928,
    0,
    0,
    0.213 - c * 0.213 + s * 0.143,
    0.715 + c * 0.285 + s * 0.140,
    0.072 - c * 0.072 - s * 0.283,
    0,
    0,
    0.213 - c * 0.213 - s * 0.787,
    0.715 - c * 0.715 + s * 0.715,
    0.072 + c * 0.928 + s * 0.072,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ];
}
