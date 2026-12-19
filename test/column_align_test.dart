import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/widgets/question_view.dart';

void main() {
  test('83,5 trừ 46,75 căn thẳng dấu phẩy, thêm một số 0 xám', () {
    final (a, b, aZeros, bZeros) = alignColumnNumbers('83,5', '46,75');
    expect(a, '83,5');
    expect(aZeros, 1);
    expect(b, '46,75');
    expect(bZeros, 0);
  });

  test('số nguyên với số thập phân', () {
    final (a, b, aZeros, bZeros) = alignColumnNumbers('125', '3,75');
    expect(a, '125,');
    expect(aZeros, 2);
    expect(b, '\u2007\u20073,75');
    expect(bZeros, 0);
  });

  test('hai số nguyên đệm trái cho thẳng hàng', () {
    final (a, b, aZeros, bZeros) = alignColumnNumbers('93726', '12345');
    expect(a, '93726');
    expect(b, '12345');
    expect(aZeros + bZeros, 0);
    final (c, d, _, _) = alignColumnNumbers('68475', '24639');
    expect(c.length, d.length);
    final (e, f, _, _) = alignColumnNumbers('86420', '2');
    expect(e, '86420');
    expect(f, '\u2007\u2007\u2007\u20072');
  });
}
