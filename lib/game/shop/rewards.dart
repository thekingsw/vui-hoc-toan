// Luật nhận xu (SPEC giao diện mục 8) — cố định, không ngẫu nhiên.
// Mọi khoản đều nhận qua reward_log theo khóa để chống nhận lặp.

import '../boss/boss_logic.dart';

/// Trả lời đúng một câu lần đầu tiên (mỗi câu chỉ nhận một lần).
const int coinFirstCorrect = 3;

/// Xong một lượt Luyện tập.
const int coinPracticeDone = 10;

String questionRewardKey(String questionId) => 'q:$questionId';

String practiceRewardKey(String lessonId, int runIndex) =>
    'practice:$lessonId:$runIndex';

/// Số lượt Luyện tập tối đa có xu mỗi ngày cho mỗi bài (chống farm xu).
const int maxPracticeCoinsPerDay = 3;

/// Trần toàn cục số lượt Luyện tập có xu mỗi ngày cho mỗi hồ sơ
/// (ngoài trần theo từng bài — chống farm xoay nhiều bài).
const int maxPracticeCoinsPerDayTotal = 6;

/// Khóa xu Luyện tập theo ngày: `practice:<bài>:<yyyy-MM-dd>:<n>`.
String practiceRewardKeyForDay(String lessonId, String date, int n) =>
    'practice:$lessonId:$date:$n';

/// Tiền tố đếm số lần đã nhận xu Luyện tập của [lessonId] trong [date].
String practiceDayPrefix(String lessonId, String date) =>
    'practice:$lessonId:$date:';

/// Mẫu LIKE đếm tổng số lượt Luyện tập đã nhận xu trong [date]
/// (mọi bài): khóa dạng `practice:<bài>:<date>:<n>`.
String practiceDayPattern(String date) => 'practice:%:$date:%';

/// Được nhận xu xong lượt Luyện tập khi đúng ≥ 6/10 câu, chưa quá
/// [maxPracticeCoinsPerDay] lượt có xu trong ngày cho bài này và
/// chưa quá [maxPracticeCoinsPerDayTotal] lượt có xu trong ngày
/// tính mọi bài.
bool canClaimPracticeCoin({
  required int correct,
  required int total,
  required int claimedToday,
  int claimedTotalToday = 0,
}) {
  if (total <= 0) return false;
  if (claimedToday >= maxPracticeCoinsPerDay) return false;
  if (claimedTotalToday >= maxPracticeCoinsPerDayTotal) return false;
  return correct * 10 >= total * 6;
}

/// Khóa nhận xu boss theo mốc máu (tier 1..3 ứng với các mốc còn
/// nửa máu / còn 3/10 / hạ gục — xem boss_logic). Giữ nguyên định
/// dạng khóa cũ `boss:<đảo>:star<tier>` của cơ chế xu theo sao để
/// hồ sơ đã nhận xu boss trước đây không nhận trùng: tổng trọn đời
/// mỗi đảo vẫn tối đa 100 xu.
String bossHpRewardKey(String islandId, int tier) =>
    'boss:$islandId:star$tier';

/// Các khoản (khóa, xu) cần nhận khi Thử thách đánh được [hits] máu
/// trên tổng [total]: mỗi mốc máu là một khóa riêng, xu của mốc =
/// phần chênh tích lũy (mốc 1: 30, mốc 2: 30, mốc 3: 40). Nhận qua
/// reward_log nên mốc đã nhận rồi sẽ tự bỏ qua — tổng nhận đúng
/// bằng phần chênh so với lần đánh tốt nhất trước đó.
List<(String, int)> bossHpClaims(String islandId, int hits, int total) {
  final claims = <(String, int)>[];
  final reached = bossRewardReached(hits, total);
  for (var tier = 1; tier <= reached.length; tier++) {
    if (!reached[tier - 1]) break;
    final amount = bossRewardTierCoins[tier - 1] -
        (tier > 1 ? bossRewardTierCoins[tier - 2] : 0);
    claims.add((bossHpRewardKey(islandId, tier), amount));
  }
  return claims;
}
