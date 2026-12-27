/// Logic Đảo Kho Báu v3 (spec anh chốt 26/12/2026): thi theo
/// lịch, mặc định cuối tháng, anh đặt lại được trên Soạn bài;
/// mỗi đợt bé làm một lần duy nhất 15 câu; thưởng chia 2 loại
/// thi tháng (ít hơn) và thi giữa kỳ/cuối kỳ (nhiều hơn), không
/// voucher; vật phẩm là bộ đồ limited mỗi tháng một bộ khác
/// nhau; khung avatar + huy hiệu là một bộ dùng chung, đạt mốc
/// thành tích là tự nhận. Logic thuần, có unit test.

enum TreasureKind { month, term }

/// Số câu mỗi đợt thi.
const int treasureQuestionCount = 15;

/// Xu thưởng theo số câu đúng (0..15) và loại đợt thi.
/// Thi tháng: dưới 8 đúng 20 xu khuyến khích, 8–10: 50,
/// 11–12: 100, 13–14: 150, 15/15: 250. Thi kỳ gấp đôi.
int treasureRewardCoins(int correct, TreasureKind kind) {
  final base = switch (correct) {
    >= 15 => 250,
    >= 13 => 150,
    >= 11 => 100,
    >= 8 => 50,
    _ => 20,
  };
  return kind == TreasureKind.term ? base * 2 : base;
}

/// Đạt bộ đồ limited của đợt khi đúng ít nhất 8/15 (qua nửa
/// bài): bé yếu vẫn có xu khuyến khích nhưng bộ đồ là phần
/// thưởng cho nỗ lực thật, giữ giá trị sưu tầm.
bool treasureEarnsLimitedOutfit(int correct) => correct >= 8;

/// Mã bộ đồ limited theo tháng của đợt thi, ví dụ `kb-2027-01`.
/// Mỗi tháng một bộ khác nhau, không bán trong shop.
String treasureOutfitId(DateTime eventDate) =>
    'kb-${eventDate.year}-${eventDate.month.toString().padLeft(2, '0')}';

/// Khóa chống nhận thưởng lặp cho một đợt thi của một hồ sơ.
String treasureRewardKey(String eventId) => 'treasure:$eventId';

/// Ngày thi mặc định của một tháng: ngày cuối tháng.
DateTime treasureDefaultDate(int year, int month) =>
    DateTime(year, month + 1, 0);

/// Trạng thái một đợt thi so với hôm nay: sắp mở (trong 7 ngày
/// tới, hiện banner đếm ngược + thông báo mỗi ngày một lần),
/// đang mở (đúng ngày thi), đã qua.
enum TreasurePhase { upcoming, open, past }

TreasurePhase treasurePhase(DateTime eventDate, DateTime today) {
  final e = DateTime(eventDate.year, eventDate.month, eventDate.day);
  final t = DateTime(today.year, today.month, today.day);
  if (t.isAfter(e)) return TreasurePhase.past;
  if (t.isAtSameMomentAs(e)) return TreasurePhase.open;
  return TreasurePhase.upcoming;
}

/// Có hiện banner/thông báo đếm ngược không: trong 7 ngày
/// trước ngày thi (kể cả ngày thi).
bool treasureShouldAnnounce(DateTime eventDate, DateTime today) {
  final e = DateTime(eventDate.year, eventDate.month, eventDate.day);
  final t = DateTime(today.year, today.month, today.day);
  final diff = e.difference(t).inDays;
  return diff >= 0 && diff <= 7;
}

/// Mốc thành tích dùng chung cho khung avatar + huy hiệu: đạt
/// mốc là tự nhận, không mua bằng xu. [totalEvents] tổng số
/// đợt đã thi, [perfectCount] số đợt đúng 15/15, [outfitCount]
/// số bộ đồ limited đã sưu tầm.
List<String> treasureMilestones({
  required int totalEvents,
  required int perfectCount,
  required int outfitCount,
}) {
  final earned = <String>[];
  if (totalEvents >= 1) earned.add('kb-huy-hieu-dau-tien');
  if (totalEvents >= 3) earned.add('kb-huy-hieu-3-dot');
  if (totalEvents >= 6) earned.add('khung-kb-6-dot');
  if (totalEvents >= 12) earned.add('khung-kb-12-dot');
  if (perfectCount >= 1) earned.add('kb-huy-hieu-diem-tuyet-doi');
  if (perfectCount >= 3) earned.add('khung-kb-3-lan-tuyet-doi');
  if (outfitCount >= 3) earned.add('kb-huy-hieu-suu-tam-3-bo');
  if (outfitCount >= 6) earned.add('khung-kb-suu-tam-6-bo');
  return earned;
}
