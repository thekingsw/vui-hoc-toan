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

/// Kim cương: xu đặc biệt chỉ Đảo Kho Báu mới có (anh chốt
/// 27/12/2026), tích lũy không mất, đổi vật phẩm trong cửa
/// hàng riêng của đảo, shop thường không bán. Mỗi đợt thi
/// đạt mốc được kim cương tương ứng; thi kỳ gấp đôi.
int treasureRewardDiamonds(int correct, TreasureKind kind) {
  final base = switch (correct) {
    >= 15 => 8,
    >= 13 => 5,
    >= 11 => 3,
    >= 8 => 2,
    _ => 1,
  };
  return kind == TreasureKind.term ? base * 2 : base;
}

/// Một vật phẩm trong cửa hàng Đảo Kho Báu.
class TreasureShopItem {
  const TreasureShopItem({
    required this.id,
    required this.name,
    required this.diamonds,
    required this.asset,
    this.limited = false,
  });

  final String id;
  final String name;
  final int diamonds;
  final String asset;

  /// true: limited theo tháng, qua tháng hết bán.
  final bool limited;
}

/// Cửa hàng đảo: nhóm thường trực (chưa đủ kim cương thì tích
/// tiếp đợt sau vẫn mua được) + bộ limited tháng này.
List<TreasureShopItem> treasureShopItems(DateTime eventDate) => [
      TreasureShopItem(
        id: treasureOutfitId(eventDate),
        name: 'Bộ thuyền trưởng limited tháng này',
        diamonds: 6,
        asset: 'assets/images/treasure_outfit.webp',
        limited: true,
      ),
      const TreasureShopItem(
        id: 'kb-khung-avatar',
        name: 'Khung avatar kho báu',
        diamonds: 4,
        asset: 'assets/images/treasure_frame.webp',
      ),
      const TreasureShopItem(
        id: 'kb-huy-hieu-vang',
        name: 'Huy hiệu kho báu vàng',
        diamonds: 3,
        asset: 'assets/images/treasure_badge.webp',
      ),
    ];

/// Tên hiển thị cho bé của mốc thành tích Đảo Kho Báu.
String treasureMilestoneName(String id) => switch (id) {
      'kb-huy-hieu-dau-tien' => 'Huy hiệu Chuyến đi đầu tiên',
      'kb-huy-hieu-3-dot' => 'Huy hiệu Thuyền trưởng bền bỉ (3 đợt)',
      'khung-kb-6-dot' => 'Khung avatar Kho báu 6 đợt',
      'khung-kb-12-dot' => 'Khung avatar Kho báu 12 đợt',
      'kb-huy-hieu-diem-tuyet-doi' => 'Huy hiệu Điểm tuyệt đối 15/15',
      'khung-kb-3-lan-tuyet-doi' => 'Khung avatar 3 lần tuyệt đối',
      'kb-huy-hieu-suu-tam-3-bo' => 'Huy hiệu Sưu tầm 3 bộ limited',
      _ => id,
    };
