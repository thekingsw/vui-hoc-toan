import 'dart:math';

/// Logic thuần cho mini game mùa vụ «Châu rơi Noel»: sinh phép tính
/// cộng/trừ phạm vi 20 theo mức khó tăng dần, đáp án nhiễu, xu theo
/// số câu đúng + trần ngày, và kiểm tra season đang mở. Không đụng
/// Flutter/DB để unit test được.

/// Tổng thời gian một lượt (giây).
const int noelRoundSeconds = 60;

/// Mỗi 5 câu đúng được 1 xu.
const int noelCorrectPerCoin = 5;

/// Trần xu Noel mỗi ngày (cố ý khó chạm: cần 250 câu đúng/ngày).
const int noelMaxCoinsPerDay = 50;

/// Game id ghi vào minigame_stats.
const String noelGameId = 'noel_ornament';

/// Một phép tính của quả châu rơi.
class NoelQuestion {
  const NoelQuestion({
    required this.a,
    required this.b,
    required this.isAdd,
    required this.answer,
    required this.choices,
  });

  final int a;
  final int b;
  final bool isAdd;
  final int answer;

  /// 4 lựa chọn (gồm đáp án đúng), đã xáo trộn.
  final List<int> choices;

  /// Dạng hiển thị trên quả châu, vd «7 + 8 = ?».
  String get label => '$a ${isAdd ? '+' : '-'} $b = ?';
}

/// Mức khó theo thời gian đã trôi trong lượt (giây):
/// 0–10s mức 0 (không nhớ, kết quả ≤ 10), 10–35s mức 1 (cộng có nhớ
/// tới 20), 35–60s mức 2 (trừ có nhớ trong 20). Phép tính có nhớ
/// chiếm phần lớn lượt để bé luyện thuộc lòng bảng cộng/trừ.
int noelLevelForElapsed(double elapsedSeconds) {
  if (elapsedSeconds < 10) return 0;
  if (elapsedSeconds < 35) return 1;
  return 2;
}

/// Bậc khó tối đa (tăng dần theo số ván liên tục đạt ≥ 5 xu).
const int noelMaxDifficultyLevel = 5;

/// Số xu một ván cần đạt để tính vào chuỗi lên bậc.
const int noelCoinsForStreak = 5;

/// Số ván liên tục đạt ≥ [noelCoinsForStreak] xu thì lên 1 bậc khó.
const int noelStreakForLevelUp = 5;

/// Thời gian một quả châu rơi từ trên xuống đất (giây): đầu lượt
/// ~3,2s, cuối lượt ~2,1s — nhanh dần đều theo thời gian (gia tốc
/// chậm hơn bản đầu ~30% để bé kịp nhìn phép tính + đáp án).
/// Bậc khó [difficultyLevel] (0–5) chia thời gian rơi cho
/// (1 + 0,1 × bậc): bậc càng cao châu rơi càng nhanh.
double noelFallSeconds(double elapsedSeconds, {int difficultyLevel = 0}) {
  final t = (elapsedSeconds / noelRoundSeconds).clamp(0.0, 1.0);
  final base = 3.2 - 1.1 * t;
  final level = difficultyLevel.clamp(0, noelMaxDifficultyLevel);
  return base / (1 + 0.1 * level);
}

/// Trạng thái độ khó tăng dần của một hồ sơ: [streak] = số ván
/// liên tục gần nhất đạt ≥ 5 xu, [level] = bậc khó hiện tại (0–5).
class NoelDifficultyState {
  const NoelDifficultyState({this.streak = 0, this.level = 0});

  final int streak;
  final int level;
}

/// Tính trạng thái độ khó sau một ván kiếm được [coinsEarned] xu
/// (xu đáng được của ván theo số câu đúng, chưa tính trần ngày —
/// chạm trần ngày không làm gãy chuỗi của bé chơi giỏi).
/// - Đạt ≥ 5 xu: chuỗi +1; đủ 5 ván liên tục thì lên 1 bậc
///   (tối đa bậc 5) và chuỗi về 0.
/// - Không đạt: chuỗi về 0, bậc khó giữ nguyên.
({NoelDifficultyState state, bool leveledUp}) nextNoelDifficulty(
    NoelDifficultyState current, int coinsEarned) {
  final level = current.level.clamp(0, noelMaxDifficultyLevel);
  if (coinsEarned < noelCoinsForStreak) {
    return (
      state: NoelDifficultyState(streak: 0, level: level),
      leveledUp: false
    );
  }
  final streak = current.streak + 1;
  if (streak >= noelStreakForLevelUp) {
    final newLevel = level + 1 > noelMaxDifficultyLevel
        ? noelMaxDifficultyLevel
        : level + 1;
    return (
      state: NoelDifficultyState(streak: 0, level: newLevel),
      leveledUp: newLevel > level
    );
  }
  return (
    state: NoelDifficultyState(streak: streak, level: level),
    leveledUp: false
  );
}

/// Xu nhận được cho [correct] câu đúng trong một lượt (chưa tính trần ngày).
int noelCoinsForCorrect(int correct) =>
    correct <= 0 ? 0 : correct ~/ noelCorrectPerCoin;

/// Khóa nhận xu Noel: `noel:$date:$n` (n = xu thứ n trong ngày).
String noelRewardKey(String date, int n) => 'noel:$date:$n';

/// Tiền tố khóa để đếm số xu Noel đã nhận hôm nay.
String noelDayPrefix(String date) => 'noel:$date:';

/// Số xu còn nhận được hôm nay theo trần [noelMaxCoinsPerDay].
int noelCoinsRemaining(int claimedToday) {
  final left = noelMaxCoinsPerDay - claimedToday;
  return left < 0 ? 0 : left;
}

/// Sinh 3 đáp án nhiễu hợp lý cho [answer]: gần đáp án đúng
/// (±1, ±2, ±10), kèm kết quả phép tính ngược khi hợp lệ
/// (vd câu trừ thì nhiễu bằng a + b), luôn trong 0–20, không trùng
/// nhau và khác đáp án đúng.
List<int> noelDistractors(int answer, int a, int b, bool isAdd, Random rng) {
  final candidates = <int>[];
  void add(int v) {
    if (v >= 0 && v <= 20 && v != answer && !candidates.contains(v)) {
      candidates.add(v);
    }
  }

  add(answer + 1);
  add(answer - 1);
  add(answer + 2);
  add(answer - 2);
  add(answer + 10);
  add(answer - 10);
  // Nhầm phép tính: cộng thay trừ / trừ thay cộng.
  add(isAdd ? (a - b).abs() : a + b);
  candidates.shuffle(rng);
  final picked = candidates.take(3).toList();
  // Dự phòng: điền số gần nhất chưa dùng (hầu như không bao giờ tới).
  var d = 1;
  while (picked.length < 3 && d <= 20) {
    for (final v in [answer + d, answer - d]) {
      if (picked.length >= 3) break;
      if (v >= 0 && v <= 20 && v != answer && !picked.contains(v)) {
        picked.add(v);
      }
    }
    d++;
  }
  return picked;
}

/// Sinh một phép tính theo [level] (0/1/2, xem [noelLevelForElapsed]).
NoelQuestion makeNoelQuestion(int level, Random rng) {
  final (a, b, isAdd) = switch (level) {
    <= 0 => _level0(rng),
    1 => _level1(rng),
    _ => _level2(rng),
  };
  final answer = isAdd ? a + b : a - b;
  final choices = [answer, ...noelDistractors(answer, a, b, isAdd, rng)]
    ..shuffle(rng);
  return NoelQuestion(
      a: a, b: b, isAdd: isAdd, answer: answer, choices: choices);
}

/// Mức 0: cộng/trừ không nhớ, kết quả ≤ 10 (bảng cộng trừ phạm vi 10).
(int, int, bool) _level0(Random rng) {
  if (rng.nextBool()) {
    final a = 2 + rng.nextInt(8); // 2..9
    final b = 1 + rng.nextInt(10 - a); // tổng 3..10
    return (a, b, true);
  }
  final a = 3 + rng.nextInt(8); // 3..10
  final b = 1 + rng.nextInt(a - 1); // hiệu 1..9
  return (a, b, false);
}

/// Mức 1: cộng có nhớ tới 20 (một chữ số + một chữ số qua 10,
/// hoặc hai chữ số + một chữ số có nhớ ở hàng đơn vị).
(int, int, bool) _level1(Random rng) {
  if (rng.nextBool()) {
    final a = 6 + rng.nextInt(4); // 6..9
    final b = (11 - a) + rng.nextInt(a - 1); // tổng 11..18, có nhớ
    return (a, b, true);
  }
  final a = 12 + rng.nextInt(8); // 12..19
  final ones = a % 10;
  final maxB = 20 - a; // giữ tổng ≤ 20
  final minB = 10 - ones; // nhớ ở hàng đơn vị
  final b = minB + rng.nextInt(maxB - minB + 1);
  return (a, b, true);
}

/// Mức 2: trừ có nhớ trong phạm vi 20 (hàng đơn vị của số bị trừ
/// nhỏ hơn số trừ nên phải mượn 1 chục).
(int, int, bool) _level2(Random rng) {
  final a = 11 + rng.nextInt(8); // 11..18
  final ones = a % 10;
  final b = (ones + 1) + rng.nextInt(9 - ones); // ones+1 .. 9
  return (a, b, false);
}

/// Cấu hình season mini game tải từ Soạn bài (season.json).
class SeasonConfig {
  const SeasonConfig({
    required this.enabled,
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
  });

  final bool enabled;
  final String id;
  final String name;

  /// Ngày bắt đầu/kết thúc dạng yyyy-MM-dd (rỗng = chưa đặt).
  final String startDate;
  final String endDate;
}

/// Đọc cấu hình season từ JSON đã giải mã; trả null nếu cấu trúc lạ.
SeasonConfig? parseSeasonConfig(dynamic json) {
  if (json is! Map) return null;
  final m = Map<String, dynamic>.from(json);
  final enabledRaw = m['enabled'];
  final enabled = enabledRaw == true || enabledRaw == 1;
  return SeasonConfig(
    enabled: enabled,
    id: m['id'] as String? ?? '',
    name: m['name'] as String? ?? '',
    startDate: m['start_date'] as String? ?? '',
    endDate: m['end_date'] as String? ?? '',
  );
}

final _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Season có đang mở vào ngày [today] (yyyy-MM-dd) không:
/// phải bật + ngày hiện tại nằm trong [startDate, endDate].
/// Thiếu/sai định dạng ngày → đóng (an toàn: ẩn thẻ trò chơi).
bool seasonIsOpen(SeasonConfig? config, String today) {
  if (config == null || !config.enabled) return false;
  if (!_datePattern.hasMatch(config.startDate) ||
      !_datePattern.hasMatch(config.endDate) ||
      !_datePattern.hasMatch(today)) {
    return false;
  }
  return today.compareTo(config.startDate) >= 0 &&
      today.compareTo(config.endDate) <= 0;
}
