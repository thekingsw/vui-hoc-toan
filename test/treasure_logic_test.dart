import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/game/treasure_logic.dart';

void main() {
  group('thưởng Đảo Kho Báu', () {
    test('thi tháng theo bậc điểm', () {
      expect(treasureRewardCoins(0, TreasureKind.month), 20);
      expect(treasureRewardCoins(7, TreasureKind.month), 20);
      expect(treasureRewardCoins(8, TreasureKind.month), 50);
      expect(treasureRewardCoins(10, TreasureKind.month), 50);
      expect(treasureRewardCoins(11, TreasureKind.month), 100);
      expect(treasureRewardCoins(12, TreasureKind.month), 100);
      expect(treasureRewardCoins(13, TreasureKind.month), 150);
      expect(treasureRewardCoins(14, TreasureKind.month), 150);
      expect(treasureRewardCoins(15, TreasureKind.month), 250);
    });

    test('thi kỳ gấp đôi thi tháng', () {
      for (var c = 0; c <= 15; c++) {
        expect(treasureRewardCoins(c, TreasureKind.term),
            treasureRewardCoins(c, TreasureKind.month) * 2);
      }
    });

    test('bộ đồ limited cần đúng ít nhất 8/15', () {
      expect(treasureEarnsLimitedOutfit(7), isFalse);
      expect(treasureEarnsLimitedOutfit(8), isTrue);
      expect(treasureEarnsLimitedOutfit(15), isTrue);
    });

    test('mã bộ đồ theo tháng', () {
      expect(treasureOutfitId(DateTime(2027, 1, 31)), 'kb-2027-01');
      expect(treasureOutfitId(DateTime(2026, 12, 5)), 'kb-2026-12');
    });
  });

  group('lịch thi', () {
    test('mặc định cuối tháng', () {
      expect(treasureDefaultDate(2027, 1), DateTime(2027, 1, 31));
      expect(treasureDefaultDate(2027, 2), DateTime(2027, 2, 28));
      expect(treasureDefaultDate(2028, 2), DateTime(2028, 2, 29));
    });

    test('trạng thái đợt thi', () {
      final e = DateTime(2027, 1, 31);
      expect(treasurePhase(e, DateTime(2027, 1, 30)),
          TreasurePhase.upcoming);
      expect(treasurePhase(e, DateTime(2027, 1, 31, 20)),
          TreasurePhase.open);
      expect(treasurePhase(e, DateTime(2027, 2, 1)), TreasurePhase.past);
    });

    test('thông báo trong 7 ngày trước', () {
      final e = DateTime(2027, 1, 31);
      expect(treasureShouldAnnounce(e, DateTime(2027, 1, 23)), isFalse);
      expect(treasureShouldAnnounce(e, DateTime(2027, 1, 24)), isTrue);
      expect(treasureShouldAnnounce(e, DateTime(2027, 1, 31)), isTrue);
      expect(treasureShouldAnnounce(e, DateTime(2027, 2, 1)), isFalse);
    });
  });

  group('mốc thành tích dùng chung', () {
    test('chưa thi chưa có gì', () {
      expect(
          treasureMilestones(
              totalEvents: 0, perfectCount: 0, outfitCount: 0),
          isEmpty);
    });

    test('đạt mốc tự nhận huy hiệu và khung', () {
      final m = treasureMilestones(
          totalEvents: 6, perfectCount: 1, outfitCount: 3);
      expect(m, contains('kb-huy-hieu-dau-tien'));
      expect(m, contains('khung-kb-6-dot'));
      expect(m, contains('kb-huy-hieu-diem-tuyet-doi'));
      expect(m, contains('kb-huy-hieu-suu-tam-3-bo'));
      expect(m, isNot(contains('khung-kb-12-dot')));
    });
  });
}
