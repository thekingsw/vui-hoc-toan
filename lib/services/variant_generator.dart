import 'dart:math';

import '../models/question.dart';
import 'scoring.dart';
import 'validator.dart';

/// Sinh câu biến thể từ câu gốc bằng cách thay số trong biểu thức
/// kiểm chứng (calc) rồi tính lại đáp án.
///
/// Nguyên tắc an toàn (thà không sinh còn hơn sinh câu sai):
/// - Chỉ áp dụng cho mcq / fill_number / column_calc có calc.
/// - Chỉ thay số nào xuất hiện trong đề bài (dữ kiện bé nhìn thấy);
///   hằng số đổi đơn vị (100, 1000...) không có trong đề thì giữ nguyên.
/// - Đáp án mới phải tính được chính xác bằng phân số, không âm,
///   khác đáp án cũ, định dạng theo đáp án cũ.
/// - Câu biến thể phải qua validator của app; không qua thì bỏ,
///   dùng nguyên câu gốc.
/// Câu biến thể giữ nguyên id của câu gốc để hộp ôn cập nhật đúng.

class CalcValue {
  CalcValue(BigInt n, BigInt d) {
    if (d == BigInt.zero) throw const FormatException('chia cho 0');
    if (d < BigInt.zero) {
      n = -n;
      d = -d;
    }
    final g = _gcd(n.abs(), d);
    num = n ~/ g;
    den = d ~/ g;
  }

  late final BigInt num;
  late final BigInt den;

  static BigInt _gcd(BigInt a, BigInt b) {
    while (b != BigInt.zero) {
      final t = a % b;
      a = b;
      b = t;
    }
    return a == BigInt.zero ? BigInt.one : a;
  }

  factory CalcValue.fromDecimal(String s) {
    final t = s.trim().replaceAll(',', '.');
    final neg = t.startsWith('-');
    final body = neg ? t.substring(1) : t;
    final parts = body.split('.');
    if (parts.length == 1) {
      return CalcValue(BigInt.parse(body) * (neg ? -BigInt.one : BigInt.one),
          BigInt.one);
    }
    final digits = parts[0] + parts[1];
    var n = BigInt.parse(digits);
    if (neg) n = -n;
    return CalcValue(n, BigInt.from(10).pow(parts[1].length));
  }

  CalcValue operator +(CalcValue o) => CalcValue(num * o.den + o.num * den, den * o.den);
  CalcValue operator -(CalcValue o) => CalcValue(num * o.den - o.num * den, den * o.den);
  CalcValue operator *(CalcValue o) => CalcValue(num * o.num, den * o.den);
  CalcValue operator /(CalcValue o) => CalcValue(num * o.den, den * o.num);
  CalcValue operator -() => CalcValue(-num, den);

  bool get isNegative => num < BigInt.zero;
  bool get isInteger => den == BigInt.one;

  /// Làm tròn tới [places] chữ số thập phân (nửa lên).
  CalcValue roundTo(int places) {
    final scale = BigInt.from(10).pow(places);
    final scaled = num * scale;
    var q = scaled ~/ den;
    final r = scaled - q * den;
    if ((r.abs() * BigInt.two) >= den) {
      q += scaled < BigInt.zero ? -BigInt.one : BigInt.one;
    }
    return CalcValue(q, scale);
  }

  @override
  bool operator ==(Object other) =>
      other is CalcValue && num == other.num && den == other.den;

  @override
  int get hashCode => Object.hash(num, den);
}

/// Tính biểu thức calc (Fraction/Decimal/round/int + số + toán tử).
/// Trả null nếu không tính được.
CalcValue? evalCalc(String expr) => evalCalcTrace(expr)?.$1;

/// Như [evalCalc] nhưng kèm giá trị mọi bước trung gian theo thứ tự
/// tính, để chốt chặn biến thể so dạng từng bước với câu gốc
/// (vụ 18/12/2026: 24 bánh chia 6 hộp đổi thành 51 bánh, đáp án
/// cuối 51:3=17 vẫn nguyên nhưng bước 51:6=8,5 bánh/hộp vô lý).
(CalcValue, List<CalcValue>)? evalCalcTrace(String expr) {
  try {
    final p = _Parser(expr);
    final v = p.parseExpr();
    p.expectEnd();
    return (v, p.trace);
  } catch (_) {
    return null;
  }
}

/// Số chữ số thập phân cần để viết đúng giá trị này; 999 nếu không
/// viết được dạng thập phân hữu hạn (vd 1/3).
int _decimalPlaces(CalcValue v) {
  var d = v.den;
  var twos = 0;
  var fives = 0;
  while (d % BigInt.two == BigInt.zero) {
    d ~/= BigInt.two;
    twos++;
  }
  while (d % BigInt.from(5) == BigInt.zero) {
    d ~/= BigInt.from(5);
    fives++;
  }
  if (d != BigInt.one) return 999;
  return twos > fives ? twos : fives;
}

class _Parser {
  _Parser(this.s);
  final String s;
  int i = 0;

  /// Giá trị từng phép tính theo thứ tự thực hiện.
  final List<CalcValue> trace = [];

  CalcValue _record(CalcValue v) {
    trace.add(v);
    return v;
  }

  void _skip() {
    while (i < s.length && (s[i] == ' ' || s[i] == '\t')) {
      i++;
    }
  }

  bool _eat(String c) {
    _skip();
    if (i < s.length && s[i] == c) {
      i++;
      return true;
    }
    return false;
  }

  void expectEnd() {
    _skip();
    if (i != s.length) throw const FormatException('thừa ký tự');
  }

  CalcValue parseExpr() {
    var v = _parseTerm();
    while (true) {
      if (_eat('+')) {
        v = _record(v + _parseTerm());
      } else if (_eat('-')) {
        v = _record(v - _parseTerm());
      } else {
        return v;
      }
    }
  }

  CalcValue _parseTerm() {
    var v = _parseFactor();
    while (true) {
      if (_eat('*')) {
        v = _record(v * _parseFactor());
      } else if (_eat('/')) {
        v = _record(v / _parseFactor());
      } else {
        return v;
      }
    }
  }

  CalcValue _parseFactor() {
    _skip();
    if (_eat('-')) return -_parseFactor();
    if (_eat('(')) {
      final v = parseExpr();
      if (!_eat(')')) throw const FormatException('thiếu )');
      return v;
    }
    // Số
    final m = RegExp(r'\d+(\.\d+)?').matchAsPrefix(s, i);
    if (m != null) {
      i = m.end;
      return CalcValue.fromDecimal(m.group(0)!);
    }
    // Hàm
    final idm = RegExp(r'[A-Za-z]+').matchAsPrefix(s, i);
    if (idm != null) {
      final name = idm.group(0)!;
      i = idm.end;
      if (!_eat('(')) throw const FormatException('thiếu (');
      switch (name) {
        case 'Fraction':
          final a = parseExpr();
          if (!_eat(',')) throw const FormatException('Fraction thiếu ,');
          final b = parseExpr();
          if (!_eat(')')) throw const FormatException('thiếu )');
          return _record(a / b);
        case 'Decimal':
          _skip();
          String str;
          if (i < s.length && (s[i] == "'" || s[i] == '"')) {
            final q = s[i];
            final end = s.indexOf(q, i + 1);
            if (end < 0) throw const FormatException('thiếu dấu nháy');
            str = s.substring(i + 1, end);
            i = end + 1;
          } else {
            final nm = RegExp(r'-?\d+(\.\d+)?').matchAsPrefix(s, i);
            if (nm == null) throw const FormatException('Decimal lạ');
            str = nm.group(0)!;
            i = nm.end;
          }
          if (!_eat(')')) throw const FormatException('thiếu )');
          return CalcValue.fromDecimal(str);
        case 'round':
          final v = parseExpr();
          var places = 0;
          if (_eat(',')) {
            final p = parseExpr();
            if (!p.isInteger) throw const FormatException('round places');
            places = p.num.toInt();
          }
          if (!_eat(')')) throw const FormatException('thiếu )');
          return _record(v.roundTo(places));
        case 'int':
          final v = parseExpr();
          if (!_eat(')')) throw const FormatException('thiếu )');
          return _record(CalcValue(v.num ~/ v.den, BigInt.one));
      }
    }
    throw const FormatException('không đọc được');
  }
}

/// Định dạng giá trị theo mẫu đáp án cũ (phân số / thập phân / nguyên).
/// Trả null nếu không biểu diễn đúng được theo mẫu.
String? _formatLike(CalcValue v, String sample) {
  final s = sample.trim();
  if (s.contains('/')) {
    if (v.isNegative) return null;
    return '${v.num}/${v.den}';
  }
  if (s.contains(',') || s.contains('.')) {
    final decPart = s.split(RegExp(r'[,.]')).last;
    final places = decPart.length;
    final r = v.roundTo(places);
    if (r != v) return null; // làm tròn làm đổi giá trị → không chắc chắn
    final scale = BigInt.from(10).pow(places);
    final scaled = (r.num * scale) ~/ r.den;
    final neg = scaled < BigInt.zero;
    final abs = scaled.abs().toString().padLeft(places + 1, '0');
    final intPart = abs.substring(0, abs.length - places);
    final fracPart = abs.substring(abs.length - places);
    return '${neg ? '-' : ''}$intPart,$fracPart';
  }
  // Số nguyên
  if (!v.isInteger) return null;
  return '${v.num}';
}

/// Sinh số thay thế cùng dạng với số cũ (giữ số chữ số / chữ số thập phân).
///
/// Hằng số lũy thừa của 10 (10, 100, 1000, 0.1, 0.01, 0.001...) KHÔNG
/// bao giờ đổi: đó là ý nghĩa của bài nhân/chia nhẩm và đổi đơn vị.
/// Vụ P 15/12/2026: "Nhân nhẩm 235,4 với 0,001" bị đổi thành
/// "951,8 × 8,939" vì 0.001 chỉ được giữ dạng 1 chữ số nguyên +
/// 3 chữ số thập phân. Số có phần nguyên 0 cũng phải giữ nguyên 0.
String? _replacementFor(String old, Random rnd) {
  const powersOfTen = {
    '10',
    '100',
    '1000',
    '10000',
    '100000',
    '1000000',
    '0.1',
    '0.01',
    '0.001',
    '0.0001',
  };
  if (powersOfTen.contains(old)) return null;
  if (old.contains('.')) {
    final parts = old.split('.');
    final intLen = parts[0].length;
    final fracLen = parts[1].length;
    for (var t = 0; t < 8; t++) {
      final ip = parts[0] == '0'
          ? 0
          : intLen == 1
              ? rnd.nextInt(9) + 1
              : rnd.nextInt(9 * pow(10, intLen - 1).toInt()) +
                  pow(10, intLen - 1).toInt();
      final fp = rnd.nextInt(pow(10, fracLen).toInt());
      final cand = '$ip.${fp.toString().padLeft(fracLen, '0')}';
      if (cand != old) return cand;
    }
    return null;
  }
  final v = int.tryParse(old);
  if (v == null || v <= 0) return null;
  final digits = old.length;
  for (var t = 0; t < 8; t++) {
    final cand = digits == 1
        ? rnd.nextInt(8) + 2
        : rnd.nextInt(9 * pow(10, digits - 1).toInt()) +
            pow(10, digits - 1).toInt();
    if (cand != v) return '$cand';
  }
  return null;
}

/// Số lần [sub] xuất hiện trong [text] (không chồng lấn).
int _occurrences(String text, String sub) {
  var n = 0;
  var i = 0;
  while (true) {
    final j = text.indexOf(sub, i);
    if (j < 0) return n;
    n++;
    i = j + sub.length;
  }
}

/// Số lần [num] xuất hiện ĐỨNG RIÊNG trong [text] (không dính chữ
/// số, dấu chấm hay dấu phẩy hai bên — tức không phải một phần của
/// số khác hay số thập phân).
int _standaloneOccurrences(String text, String num) {
  return RegExp('(?<![\\d.,])${RegExp.escape(num)}(?![\\d.,])')
      .allMatches(text)
      .length;
}

/// Dạng hiển thị của [old] (số trong calc, dấu chấm) trong đề bài:
/// dấu phẩy VN ("12,5") hay dấu chấm ("12.5"). Chỉ tính khi số đó
/// xuất hiện đứng riêng trong đề.
String? _promptFormOf(String prompt, String old) {
  final vn = old.replaceAll('.', ',');
  if (_standaloneOccurrences(prompt, vn) > 0) return vn;
  if (_standaloneOccurrences(prompt, old) > 0) return old;
  return null;
}

/// Câu này có phải câu về phân số thập phân không (tag hoặc đề bài).
bool _isDecimalFractionQuestion(Question q) {
  if (q.tags.any((t) => t.contains('phan_so_thap_phan'))) return true;
  return q.prompt.contains('phân số thập phân');
}

/// CHỐT CHẶN (07/12/2026, theo ý anh): câu này có được sinh biến
/// thể không. Chỉ đổi số khi số liệu là dữ kiện thuần túy.
/// KHÔNG sinh cho câu mà ý nghĩa gắn với quan hệ giữa các số:
/// phân số/hỗn số/quy đồng/rút gọn (đổi số là đổi luôn dạng phân
/// số), so sánh (đổi số là đổi luôn thứ tự/điểm mấu chốt của bài),
/// tỉ số/phần trăm (số "đẹp" đã chọn sẵn để kết quả gọn), câu có
/// hình (hình vẽ gắn với số cũ), câu nhắc tới tử số/mẫu số/hỗn số.
/// Đổi số bằng code nhìn thì tiện nhưng sai thì sai âm thầm ngay
/// trong lúc bé đang học, nên mặc định là CẤM, chỉ mở cho câu an
/// toàn — ngược với kiểu cũ (mặc định cho, chặn sau khi đã sai).
bool _isVariantBlocked(Question q) {
  if (q.figure != null) return true;
  const blockedTags = [
    'phan_so',
    'hon_so',
    'quy_dong',
    'rut_gon',
    'so_sanh',
    'ti_so',
    'phan_tram',
  ];
  for (final t in q.tags) {
    // Tag trong dữ liệu có cả dạng gạch dưới (so_sanh) lẫn gạch
    // ngang (so-sanh-so-thap-phan) — chuẩn hóa trước khi so, không
    // thì câu so sánh gắn tag gạch ngang lọt chốt chặn (vụ 14/12:
    // on_tap_so_thap_phan_019).
    final norm = t.replaceAll('-', '_');
    for (final b in blockedTags) {
      if (norm.contains(b)) return true;
    }
  }
  final p = q.prompt;
  if (p.contains('tử số') || p.contains('mẫu số') || p.contains('hỗn số')) {
    return true;
  }
  // Câu chọn theo quan hệ so sánh ("bạn thấp hơn cao ... m",
  // "số đo lớn hơn là ... kg"): calc thường chỉ tính một phía
  // (vd chiều cao của An), đổi số có thể đảo ngược quan hệ mà
  // đáp án vẫn tính theo phía cũ — bé trả lời đúng bị chấm sai
  // (vụ Pi 14/12: An 1 m 32 cm đổi thành 1 m 76 cm, bạn thấp hơn
  // thành Bình 1,4 m nhưng đáp án app là 1,76). Câu hỏi hiệu số
  // ("nhiều hơn ... bao nhiêu") calc có phép trừ thì vẫn an toàn.
  if (p.contains('hơn') && !(q.calc?.contains('-') ?? false)) {
    return true;
  }
  // Câu chọn cực trị ("số bé nhất...", "bạn cao nhất...") cũng là
  // chọn theo quan hệ: đổi số có thể đổi luôn đối tượng được chọn
  // mà calc chỉ tính một phía. Chặn theo chữ phòng khi thiếu tag
  // so_sanh (Aria rà 14/12/2026).
  const superlatives = [
    'bé nhất',
    'lớn nhất',
    'nhỏ nhất',
    'cao nhất',
    'thấp nhất',
    'nhiều nhất',
    'ít nhất',
    'nặng nhất',
    'nhẹ nhất',
    'dài nhất',
    'ngắn nhất',
  ];
  for (final s in superlatives) {
    // "Số lớn nhất có hai chữ số là 99" là định nghĩa cố định,
    // không phải chọn trong một tập số liệu — vẫn sinh được.
    if (p.contains(s) && !p.contains('$s có ')) return true;
  }
  return false;
}

/// Thử sinh 1 câu biến thể từ [q]. Không sinh được thì trả null
/// (nơi gọi dùng nguyên câu gốc).
Question? makeVariant(Question q, {Random? random}) {
  final rnd = random ?? Random();
  if (_isVariantBlocked(q)) return null;
  if (q.type != QuestionType.mcq &&
      q.type != QuestionType.fillNumber &&
      q.type != QuestionType.columnCalc) {
    return null;
  }
  final calc = q.calc;
  final answer = q.answerText;
  if (calc == null || calc.isEmpty || answer == null) return null;
  final oldEval = evalCalcTrace(calc);
  if (oldEval == null) return null;
  final oldValue = oldEval.$1;

  // Các số trong calc; chỉ thay số xuất hiện trong đề (dữ kiện).
  final numRe = RegExp(r'\d+(\.\d+)?');
  final inCalc = <String>{};
  for (final m in numRe.allMatches(calc)) {
    inCalc.add(m.group(0)!);
  }
  final replaceMap = <String, String>{}; // số trong calc -> số mới (dạng calc)
  // NGUYÊN TẮC AN TOÀN (07/12/2026, vụ P luyện Phân số thập phân):
  // số nào đổi trong calc thì BẮT BUỘC phải đổi được y hệt trong đề.
  // Regex ranh giới từ chối số đứng cuối câu ("...là 100.") hay trước
  // dấu phẩy ("...với 2,") và số lồng trong số khác ("2" trong "25")
  // — khi đó đáp án tính theo số mới mà đề vẫn hiện số cũ, bé trả
  // lời đúng theo đề vẫn bị chấm sai. Chỉ thay số mà MỌI lần xuất
  // hiện trong đề đều đứng riêng và thay được; còn không thì giữ
  // nguyên số đó (hoặc bỏ biến thể, xem dưới).
  final promptForms = <String, String>{};
  for (final old in inCalc) {
    final form = _promptFormOf(q.prompt, old);
    if (form == null) continue;
    if (_occurrences(q.prompt, form) !=
        _standaloneOccurrences(q.prompt, form)) {
      continue; // có lần xuất hiện bị chặn (cuối câu/dấu phẩy/lồng số)
    }
    // Số xuất hiện trong calc nhiều lần hơn trong đề: lần thừa là
    // hằng số công thức trùng giá trị với dữ kiện (vd cổng 2 m và
    // chu vi ×2) — đổi là đổi cả hằng số, đáp án sai. Không phân
    // biệt được thì không đổi (mặc định cấm, rà 15/12/2026).
    if (_standaloneOccurrences(calc, old) >
        _standaloneOccurrences(q.prompt, form)) {
      continue;
    }
    final rep = _replacementFor(old, rnd);
    if (rep != null) {
      replaceMap[old] = rep;
      promptForms[old] = form;
    }
  }
  if (replaceMap.isEmpty) return null;

  // Thay trong calc (theo ranh giới số, dài trước để tránh thay lồng)
  var newCalc = calc;
  final olds = replaceMap.keys.toList()
    ..sort((a, b) => b.length.compareTo(a.length));
  for (final old in olds) {
    newCalc = newCalc.replaceAllMapped(
      RegExp(r'(?<![\d.])' + RegExp.escape(old) + r'(?![\d.])'),
      (_) => replaceMap[old]!,
    );
  }
  final newEval = evalCalcTrace(newCalc);
  if (newEval == null) return null;
  final newValue = newEval.$1;
  if (newValue.isNegative || newValue == oldValue) {
    return null;
  }
  // Mọi bước trung gian phải giữ dạng như câu gốc: gốc ra số
  // nguyên (chia hết) thì biến thể cũng phải nguyên, gốc gọn k
  // chữ số thập phân thì biến thể không được lố hơn, gốc không
  // âm thì biến thể không được âm giữa chừng. Chỉ kiểm đáp án
  // cuối là lọt ca 51 bánh chia 6 hộp (18/12/2026): đáp án 17
  // nguyên nhưng mỗi hộp 8,5 bánh.
  final oldTrace = oldEval.$2;
  final newTrace = newEval.$2;
  if (oldTrace.length != newTrace.length) return null;
  for (var k = 0; k < oldTrace.length; k++) {
    if (_decimalPlaces(newTrace[k]) > _decimalPlaces(oldTrace[k])) {
      return null;
    }
    if (!oldTrace[k].isNegative && newTrace[k].isNegative) return null;
  }
  // Câu "hơn" hỏi hiệu số: đáp án mới bằng 0 nghĩa là hai phía
  // bằng nhau, trái tiền đề "rộng hơn/nhiều hơn" trong đề (Aria
  // rà 14/12/2026). Âm đã bị loại ở trên, 0 cũng phải loại.
  if (q.prompt.contains('hơn') && newValue.num == BigInt.zero) {
    return null;
  }
  // Câu về phân số thập phân: đáp án sau khi đổi số vẫn phải là
  // phân số thập phân thật (mẫu 10/100/1000 — tức mẫu rút gọn là
  // ước của 1000 và khác 1). Không thì "8/2" thành "4/1" hay
  // "6/6 × 25" thành "1/1" — đúng số học nhưng sai ý nghĩa bài,
  // bé học sai khái niệm mà không có cách nào nhận ra.
  if (_isDecimalFractionQuestion(q) &&
      (newValue.den == BigInt.one ||
          BigInt.from(1000) % newValue.den != BigInt.zero)) {
    return null;
  }
  // Tránh đáp án quá lớn
  if (newValue.num.abs() > BigInt.from(10000000) * newValue.den) return null;
  final newAnswer = _formatLike(newValue, answer);
  if (newAnswer == null) return null;
  // Kiểm chứng: đáp án mới phải bằng giá trị tính được
  if (!numbersEqual(newAnswer, _formatLike(newValue, newAnswer) ?? '')) {
    // _formatLike(newValue, newAnswer) phải cho lại chính newAnswer
    if (_formatLike(newValue, newAnswer) != newAnswer) return null;
  }

  // Thay số trong đề theo dạng hiển thị của từng số trong đề gốc.
  // Lưới an toàn cuối: số lần thay được trong đề phải bằng đúng số
  // lần số đó xuất hiện đứng riêng trong đề gốc — lệch là do lần
  // thay trước đã làm biến dạng đề (vd số mới trùng số khác), thì
  // bỏ biến thể, dùng câu gốc.
  var newPrompt = q.prompt;
  for (final old in olds) {
    final rep = replaceMap[old]!;
    final form = promptForms[old]!;
    final repForm = form == old ? rep : rep.replaceAll('.', ',');
    final expected = _standaloneOccurrences(q.prompt, form);
    var replaced = 0;
    newPrompt = newPrompt.replaceAllMapped(
      RegExp(r'(?<![\d.,])' + RegExp.escape(form) + r'(?![\d.,])'),
      (_) {
        replaced++;
        return repForm;
      },
    );
    if (replaced != expected) return null;
  }
  if (newPrompt == q.prompt) return null;

  // Lựa chọn cho mcq: đáp án mới + 3 nhiễu quanh nó
  List<String>? newOptions;
  if (q.type == QuestionType.mcq) {
    final opts = <String>{newAnswer};
    final steps = [
      CalcValue(BigInt.one, BigInt.one),
      CalcValue(-BigInt.one, BigInt.one),
      CalcValue(BigInt.two, BigInt.one),
      CalcValue(-BigInt.two, BigInt.one),
      CalcValue(BigInt.from(10), BigInt.one),
      CalcValue(BigInt.from(-10), BigInt.one),
      CalcValue(BigInt.one, BigInt.from(10)),
      CalcValue(-BigInt.one, BigInt.from(10)),
      CalcValue(BigInt.one, BigInt.from(100)),
      CalcValue(-BigInt.one, BigInt.from(100)),
    ]..shuffle(rnd);
    for (final st in steps) {
      if (opts.length >= 4) break;
      final cand = newValue + st;
      if (cand.isNegative) continue;
      final f = _formatLike(cand, answer);
      if (f != null) opts.add(f);
    }
    if (opts.length < 4) return null;
    newOptions = opts.toList()..shuffle(rnd);
  }

  final variant = Question(
    id: q.id,
    lessonId: q.lessonId,
    type: q.type,
    difficulty: q.difficulty,
    prompt: newPrompt,
    options: newOptions ?? q.options,
    answerRaw: newAnswer,
    pairs: q.pairs,
    items: q.items,
    bank: q.bank,
    column: q.type == QuestionType.columnCalc
        ? _variantColumn(q, replaceMap)
        : q.column,
    unit: q.unit,
    hint: null, // gợi ý cũ nhắc tới số cũ (vd "Nhân 7 với 6 trước...")
      // — đổi số xong mà giữ hint thì bé làm theo số cũ; bỏ như lời
      // giải và hình (07/12/2026, lỗ cùng họ với vụ P)
    explanation: null, // lời giải cũ gắn với số cũ — bỏ để tránh sai
    calc: newCalc,
    tags: q.tags,
    figure: null, // hình cũ gắn với số cũ — bỏ
  );

  // Kiểm chứng cuối bằng validator của app (đảo giả lập 1 câu)
  final errors = validateIslandJson({
    'island_id': 'variant_check',
    'title': 'Kiểm tra biến thể',
    'order': 0,
    'lessons': [
      {'lesson_id': q.lessonId, 'kind': 'lesson', 'title': 'Bài'},
    ],
    'questions': [
      {
        'id': variant.id,
        'lesson_id': variant.lessonId,
        'type': _typeName(variant.type),
        'difficulty': variant.difficulty,
        'prompt': variant.prompt,
        'options': variant.options,
        'answer': variant.answerRaw,
        'column': variant.column,
      },
    ],
  });
  if (errors.isNotEmpty) return null;
  return variant;
}

/// Thử tối đa [tries] lần sinh biến thể cho [q]; không sinh được thì
/// trả nguyên câu gốc. Dùng cho Luyện tập và Hộp ôn để mỗi lần làm
/// bài số liệu thay đổi, tránh thuộc đề. Câu biến thể giữ nguyên id
/// của câu gốc (makeVariant đã đảm bảo) nên logAnswer / skill_stats /
/// hộp ôn vẫn ghi theo id gốc.
Question withVariant(Question q, {Random? random, int tries = 3}) {
  final rnd = random ?? Random();
  for (var i = 0; i < tries; i++) {
    final v = makeVariant(q, random: rnd);
    if (v != null) return v;
  }
  return q;
}

/// Áp biến thể cho cả danh sách câu (giữ nguyên thứ tự và id).
List<Question> withVariants(List<Question> questions, {Random? random}) {
  final rnd = random ?? Random();
  return [for (final q in questions) withVariant(q, random: rnd)];
}

/// Chỉ đổi nội dung khi gặp lại câu gốc.
Question questionForAttempt(
  Question original, {
  required bool repeated,
  Iterable<Question> reserves = const [],
  Map<String, int> lastSeen = const {},
  Random? random,
}) {
  if (!repeated) return original;
  final mode = original.variantMode;
  if (mode == 'auto' || mode == 'calc') {
    final variant = withVariant(original, random: random);
    if (mode == 'calc' || !identical(variant, original)) return variant;
  }
  if (mode != 'auto' && mode != 'reserve') return original;

  Question? oldest;
  int? oldestSeen;
  for (final reserve in reserves) {
    if (reserve.reserveOf != original.id ||
        reserve.lessonId != original.lessonId ||
        reserve.id == original.id) {
      continue;
    }
    final seen = lastSeen[reserve.id];
    if (seen == null) return reserve.asReserveFor(original);
    if (oldestSeen == null || seen < oldestSeen) {
      oldest = reserve;
      oldestSeen = seen;
    }
  }
  return oldest?.asReserveFor(original) ?? original;
}

String _typeName(QuestionType t) {
  switch (t) {
    case QuestionType.mcq:
      return 'mcq';
    case QuestionType.fillNumber:
      return 'fill_number';
    case QuestionType.trueFalse:
      return 'true_false';
    case QuestionType.trueFalse3:
      return 'true_false_3';
    case QuestionType.match:
      return 'match';
    case QuestionType.order:
      return 'order';
    case QuestionType.dragUnit:
      return 'drag_unit';
    case QuestionType.columnCalc:
      return 'column_calc';
  }
}

Map<String, dynamic>? _variantColumn(
    Question q, Map<String, String> replaceMap) {
  final col = q.column;
  if (col == null) return null;
  String swap(dynamic v) {
    var s = '$v';
    for (final e in replaceMap.entries) {
      final oldVn = e.key.replaceAll('.', ',');
      final repVn = e.value.replaceAll('.', ',');
      if (s == oldVn || s == e.key) s = repVn;
    }
    return s;
  }

  return {'a': swap(col['a']), 'op': col['op'], 'b': swap(col['b'])};
}
