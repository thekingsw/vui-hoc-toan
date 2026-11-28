import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/services/sound_service.dart';

void main() {
  group('correctFileForCombo — thang đúng 6 bậc (DESIGN F1.3)', () {
    test('câu đúng đầu tiên là bậc 1', () {
      expect(correctFileForCombo(1), 'correct_1.ogg');
    });
    test('bậc tăng theo số câu đúng liên tiếp', () {
      expect(correctFileForCombo(2), 'correct_2.ogg');
      expect(correctFileForCombo(6), 'correct_6.ogg');
    });
    test('từ 6 trở lên giữ bậc 6', () {
      expect(correctFileForCombo(7), 'correct_6.ogg');
      expect(correctFileForCombo(20), 'correct_6.ogg');
    });
    test('combo 0 hoặc âm về bậc 1', () {
      expect(correctFileForCombo(0), 'correct_1.ogg');
      expect(correctFileForCombo(-3), 'correct_1.ogg');
    });
  });

  group('gapOk — chống chồng tiếng', () {
    test('chưa đủ khoảng cách thì không phát', () {
      expect(gapOk(1000, 1050, 70), isFalse);
    });
    test('đủ khoảng cách thì phát', () {
      expect(gapOk(1000, 1070, 70), isTrue);
      expect(gapOk(1000, 2000, 40), isTrue);
    });
  });
}
