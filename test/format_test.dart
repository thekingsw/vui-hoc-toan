import 'package:flutter_test/flutter_test.dart';
import 'package:toan_lop_5/utils/format.dart';

void main() {
  group('compactNumber', () {
    test('số nhỏ viết nguyên', () {
      expect(compactNumber(0), '0');
      expect(compactNumber(355), '355');
      expect(compactNumber(9999), '9999');
    });
    test('từ 10.000 viết k', () {
      expect(compactNumber(10000), '10k');
      expect(compactNumber(10200), '10,2k');
      expect(compactNumber(999999), '1000k');
    });
    test('từ 1.000.000 viết tr', () {
      expect(compactNumber(1000000), '1tr');
      expect(compactNumber(1234567), '1,2tr');
    });
  });
}
