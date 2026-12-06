// Logic thuần cho Chai thư từ ba (SPEC F3): đọc messages.json,
// lọc thư mới phát được. Không chạm DB/mạng — test được độc lập.

/// Một lá thư đã qua kiểm tra định dạng.
class BottleMessage {
  const BottleMessage({
    required this.id,
    required this.text,
    required this.coins,
    this.notBefore,
    this.toGrade,
  });

  final String id;
  final String text;
  final int coins;

  /// YYYY-MM-DD; null = đã đến hạn.
  final String? notBefore;

  /// Lớp của bé được nhận thư (3 hoặc 5); null = gửi cả hai bé
  /// (thư cũ không có trường này vẫn tới cả hai như trước).
  final int? toGrade;
}

/// Đọc file messages.json. Mục lỗi bị bỏ riêng lẻ, không bỏ cả file.
/// Quy tắc: id không rỗng ≤ 64 ký tự; text không rỗng ≤ 200 ký tự;
/// coins nguyên 0–50 (lớn hơn cắt về 50); not_before đúng dạng
/// YYYY-MM-DD (sai dạng thì coi như đã đến hạn).
List<BottleMessage> parseMessages(Object? json) {
  if (json is! Map) return const [];
  final raw = json['messages'];
  if (raw is! List) return const [];
  final result = <BottleMessage>[];
  final seen = <String>{};
  for (final e in raw) {
    if (e is! Map) continue;
    final id = e['id'];
    final text = e['text'];
    if (id is! String || id.isEmpty || id.length > 64) continue;
    if (text is! String || text.trim().isEmpty || text.length > 200) {
      continue;
    }
    if (!seen.add(id)) continue;
    final coinsRaw = e['coins'];
    var coins = coinsRaw is num ? coinsRaw.toInt() : 0;
    if (coins < 0) coins = 0;
    if (coins > 50) coins = 50;
    final nb = e['not_before'];
    final notBefore =
        (nb is String && _isValidDate(nb)) ? nb : null;
    final tg = e['to_grade'];
    final toGrade = (tg is num && (tg.toInt() == 3 || tg.toInt() == 5))
        ? tg.toInt()
        : null;
    result.add(BottleMessage(
      id: id,
      text: text,
      coins: coins,
      notBefore: notBefore,
      toGrade: toGrade,
    ));
  }
  return result;
}

bool _isValidDate(String s) {
  if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(s)) return false;
  final p = s.split('-');
  final m = int.parse(p[1]);
  final d = int.parse(p[2]);
  return m >= 1 && m <= 12 && d >= 1 && d <= 31;
}

/// Chọn thư phát được hôm nay: chưa từng có trong DB, đã đến
/// not_before, đúng người nhận (thư gửi riêng lớp [grade] hoặc thư
/// gửi cả hai), và không vượt trần 3 thư mới/ngày (đã nhận
/// [receivedToday] thư hôm nay thì còn phát được 3 − receivedToday).
List<BottleMessage> pickNewMessages({
  required List<BottleMessage> parsed,
  required Set<String> existingIds,
  required int receivedToday,
  required String today,
  required int grade,
}) {
  final quota = 3 - receivedToday;
  if (quota <= 0) return const [];
  final result = <BottleMessage>[];
  for (final m in parsed) {
    if (result.length >= quota) break;
    if (existingIds.contains(m.id)) continue;
    if (m.toGrade != null && m.toGrade != grade) continue;
    if (m.notBefore != null && m.notBefore!.compareTo(today) > 0) continue;
    result.add(m);
  }
  return result;
}
