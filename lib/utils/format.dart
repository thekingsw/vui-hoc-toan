/// Định dạng số gọn cho HUD (F0 §2.1): < 10.000 viết nguyên;
/// từ 10.000 viết «10,2k»; từ 1.000.000 viết «1,2tr».
String compactNumber(int n) {
  if (n < 10000) return '$n';
  if (n < 1000000) {
    final v = n / 1000;
    return '${_trim(v)}k';
  }
  final v = n / 1000000;
  return '${_trim(v)}tr';
}

String _trim(double v) {
  final s = v.toStringAsFixed(1).replaceAll('.', ',');
  return s.endsWith(',0') ? s.substring(0, s.length - 2) : s;
}
