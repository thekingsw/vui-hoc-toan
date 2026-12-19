import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../models/question.dart';
import '../services/scoring.dart';
import 'figure_view.dart';
import 'fraction_view.dart';

/// Trạng thái trả lời 1 câu trong Practice / Quiz.
enum AnswerState { unanswered, correct, wrongRetry, wrongFinal }

/// Căn đặt tính theo dấu phẩy thập phân (chuẩn SGK): phần
/// nguyên đệm khoảng trắng hình cho thẳng hàng, phần thập
/// phân thiếu thì thêm 0 ở cuối (hiện màu xám). Trước đây căn
/// phải cả chuỗi nên 83,5 − 46,75 bị lệch dấu phẩy, chữ số 5
/// của 83,5 thẳng hàng phần trăm của 46,75 (anh chụp 17/12).
(String, String, int, int) alignColumnNumbers(
    String a, String b) {
  (String, String) split(String s) {
    final i = s.indexOf(',');
    return i < 0 ? (s, '') : (s.substring(0, i), s.substring(i + 1));
  }

  final (aInt, aDec) = split(a.trim());
  final (bInt, bDec) = split(b.trim());
  final intWidth = aInt.length > bInt.length ? aInt.length : bInt.length;
  final decWidth = aDec.length > bDec.length ? aDec.length : bDec.length;
  String pad(String intPart, String decPart) {
    final left = '\u2007' * (intWidth - intPart.length) + intPart;
    return decWidth == 0 ? left : '$left,$decPart';
  }

  return (
    pad(aInt, aDec),
    pad(bInt, bDec),
    decWidth - aDec.length,
    decWidth - bDec.length,
  );
}


/// Một đường nối của câu nối cặp (tọa độ trong khung hai cột).
class MatchConnection {
  const MatchConnection({
    required this.from,
    required this.to,
    required this.color,
  });

  final Offset from;
  final Offset to;
  final Color color;
}

/// Vẽ các đường cong nối cặp (anh góp ý 13/12/2026: đường nối dễ
/// hiểu hơn đánh số 1-2-3 hai cột). Mỗi cặp một màu, chấm tròn ở
/// hai đầu đường.
class MatchLinesPainter extends CustomPainter {
  const MatchLinesPainter(this.connections);

  final List<MatchConnection> connections;

  @override
  void paint(Canvas canvas, Size size) {
    for (final c in connections) {
      final paint = Paint()
        ..color = c.color
        ..strokeWidth = 3
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round;
      // Đường cong chữ S: điểm điều khiển lệch ngang để dây mềm,
      // không cắt qua chữ trong hộp.
      final dx = (c.to.dx - c.from.dx).abs() * 0.55;
      final path = Path()
        ..moveTo(c.from.dx, c.from.dy)
        ..cubicTo(
          c.from.dx + dx,
          c.from.dy,
          c.to.dx - dx,
          c.to.dy,
          c.to.dx,
          c.to.dy,
        );
      canvas.drawPath(path, paint);
      final dot = Paint()..color = c.color;
      canvas.drawCircle(c.from, 5, dot);
      canvas.drawCircle(c.to, 5, dot);
    }
  }

  @override
  bool shouldRepaint(MatchLinesPainter oldDelegate) =>
      oldDelegate.connections != connections;
}

/// Widget hiển thị 1 câu hỏi theo loại (mcq / fill_number / true_false).
/// - Gọi [onAnswered] với (đúng?, đáp án bé nhập) khi chốt đáp án.
/// - Ở Practice, [allowRetry] = true: sai lần 1 hiện gợi ý và cho thử lại.
/// - [showExplanation] do màn hình cha điều khiển sau khi chốt lần cuối.
class QuestionView extends StatefulWidget {
  const QuestionView({
    super.key,
    required this.question,
    required this.onAnswered,
    this.allowRetry = false,
    this.onRetryUsed,
    this.onSettled,
    this.onSelect,
    this.hideFeedback = false,
  });

  final Question question;
  final void Function(bool correct, String userInput) onAnswered;
  final bool allowRetry;
  final VoidCallback? onRetryUsed;

  /// Gọi khi bé chạm chọn một đáp án (để phát tiếng chạm).
  final VoidCallback? onSelect;

  /// Gọi khi câu đã chốt xong (đúng, hoặc sai lần cuối).
  final VoidCallback? onSettled;

  /// true: màn hình cha tự hiện phản hồi (khung thoại linh vật),
  /// widget không hiện hộp phản hồi của nó nữa.
  final bool hideFeedback;

  @override
  State<QuestionView> createState() => _QuestionViewState();
}

class _QuestionViewState extends State<QuestionView> {
  final _controller = TextEditingController();
  String? _selected;
  AnswerState _state = AnswerState.unanswered;
  bool _retryUsed = false;

  /// Thứ tự lựa chọn hiển thị cho câu mcq: xáo 1 lần lúc mở câu
  /// (màn hình cha dùng ValueKey(question.id) nên mỗi câu là 1 State
  /// mới) và giữ nguyên trong suốt câu, kể cả khi thử lại.
  late final List<String> _displayOptions;

  // --- Đợt C: trạng thái các loại câu mới ---
  /// match: cột phải hiển thị xáo trộn (chỉ số vào pairs).
  late final List<int> _matchRightOrder;
  int? _matchLeftSel;
  final Map<int, int> _matched = {}; // trái -> phải (chỉ số pairs)

  /// Khóa đo vị trí các hộp để vẽ đường nối + danh sách đường hiện tại.
  final _matchStackKey = GlobalKey();
  final Map<int, GlobalKey> _matchLeftKeys = {};
  final Map<int, GlobalKey> _matchRightKeys = {};
  List<MatchConnection> _matchLines = const [];

  /// order: thứ tự hiển thị xáo trộn + các mục bé đã chọn theo thứ tự.
  late final List<int> _orderDisplay;
  final List<int> _orderPicked = [];

  /// drag_unit: đơn vị đã chọn cho từng chỗ trống + ô đang chọn.
  late final List<String?> _unitPicks;
  int? _unitFocus;

  /// true_false_3: lựa chọn Đ (true) / S (false) cho từng ý, null = chưa chọn.
  final List<bool?> _tf3Picks = [null, null, null];

  @override
  void initState() {
    super.initState();
    _displayOptions = shuffledOptions(widget.question);
    final q = widget.question;
    _matchRightOrder = [
      for (var i = 0; i < (q.pairs?.length ?? 0); i++) i,
    ]..shuffle();
    _orderDisplay = [
      for (var i = 0; i < (q.items?.length ?? 0); i++) i,
    ]..shuffle();
    final blanks = q.prompt.split('___').length - 1;
    _unitPicks = List<String?>.filled(blanks, null);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(String input) {
    if (_state == AnswerState.correct ||
        _state == AnswerState.wrongFinal) {
      return;
    }
    final correct = checkAnswer(widget.question, input);
    setState(() {
      if (correct) {
        _state = AnswerState.correct;
      } else if (widget.allowRetry && !_retryUsed) {
        _state = AnswerState.wrongRetry;
        _retryUsed = true;
        widget.onRetryUsed?.call();
      } else {
        _state = AnswerState.wrongFinal;
      }
    });
    widget.onAnswered(correct, input);
    if (_state == AnswerState.correct || _state == AnswerState.wrongFinal) {
      widget.onSettled?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (q.type != QuestionType.dragUnit)
          RichMathText(q.prompt, fontSize: 20, fontWeight: FontWeight.w600),
        if (q.figure != null) FigureView(figure: q.figure!),
        if (q.unit != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Đơn vị đáp án: ${q.unit}',
              style: const TextStyle(fontSize: 14, color: Colors.grey),
            ),
          ),
        const SizedBox(height: 20),
        _buildInput(q),
        const SizedBox(height: 16),
        if (!widget.hideFeedback && _state == AnswerState.wrongRetry) ...[
          _feedbackBox(
            'Chưa đúng rồi, thử lại nhé! 💡 Gợi ý: ${q.hint ?? 'Đọc kĩ đề rồi tính lại nào.'}',
            Colors.orange,
          ),
        ],
        if (!widget.hideFeedback && _state == AnswerState.correct)
          _feedbackBox('Đúng rồi, giỏi quá! 🎉', Colors.green),
        if (!widget.hideFeedback && _state == AnswerState.wrongFinal) ...[
          _feedbackBox(
            'Đáp án đúng là: ${q.answerDisplay}${q.unit != null ? ' ${q.unit}' : ''}. Đừng buồn, mình học từ câu này nhé!',
            Colors.orange,
          ),
          if (q.explanation != null) ...[
            const SizedBox(height: 12),
            _feedbackBox('Lời giải: ${q.explanation}', Colors.blueGrey),
          ],
        ],
        if (!widget.hideFeedback &&
            _state == AnswerState.correct &&
            q.explanation != null) ...[
          const SizedBox(height: 12),
          _feedbackBox('Lời giải: ${q.explanation}', Colors.blueGrey),
        ],
      ],
    );
  }

  Widget _feedbackBox(String text, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.4)),
      ),
      child: RichMathText(text, fontSize: 16),
    );
  }

  Widget _buildInput(Question q) {
    switch (q.type) {
      case QuestionType.mcq:
        final options = _displayOptions;
        return Column(
          children: options.map((opt) {
            final isSelected = _selected == opt;
            final isAnswer = q.answerText == opt;
            Color? bg;
            if (_state == AnswerState.correct && isSelected) {
              bg = Colors.green.shade100;
            } else if (_state == AnswerState.wrongFinal && isSelected) {
              bg = Colors.orange.shade100;
            } else if (_state == AnswerState.wrongFinal && isAnswer) {
              bg = Colors.green.shade100;
            }
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: SizedBox(
                height: 56,
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: bg,
                    foregroundColor: Colors.black87,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: (_state == AnswerState.correct ||
                          _state == AnswerState.wrongFinal)
                      ? null
                      : () {
                          widget.onSelect?.call();
                          _selected = opt;
                          _submit(opt);
                        },
                  child: RichMathText(
                    opt,
                    fontSize: 19,
                    fontWeight:
                        isSelected ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ),
            );
          }).toList(),
        );
      case QuestionType.trueFalse:
        return Row(
          children: [
            Expanded(child: _boolButton('Đúng', Colors.green)),
            const SizedBox(width: 12),
            Expanded(child: _boolButton('Sai', Colors.deepOrange)),
          ],
        );
      case QuestionType.trueFalse3:
        return _buildTrueFalse3(q);
      case QuestionType.fillNumber:
        final locked = _state == AnswerState.correct ||
            _state == AnswerState.wrongFinal;
        // Đáp án là phân số (vd "1/2"): bàn phím số không gõ được '/', nên hiện thêm nút '/' để bé chèn dấu gạch phân số.
        // hiện thêm nút '/' để bé chèn dấu gạch phân số.
        final isFraction = (q.answerText ?? '').contains('/');
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _controller,
                    enabled: !locked,
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(
                          RegExp(r'[0-9,.\s/]')),
                    ],
                    style: const TextStyle(fontSize: 22),
                    decoration: InputDecoration(
                      hintText: isFraction
                          ? 'Nhập phân số, vd 1/2'
                          : 'Nhập đáp án...',
                      suffixText: q.unit,
                      border: const OutlineInputBorder(),
                    ),
                    onSubmitted: (_) => _submit(_controller.text),
                  ),
                ),
                if (isFraction) ...[
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 56,
                    height: 56,
                    child: OutlinedButton(
                      onPressed: locked
                          ? null
                          : () {
                              if (!_controller.text.contains('/')) {
                                _controller.text += '/';
                              }
                            },
                      child: const Text('/',
                          style: TextStyle(fontSize: 22)),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 56,
              child: ElevatedButton(
                onPressed:
                    locked ? null : () => _submit(_controller.text),
                child: const Text('Trả lời', style: TextStyle(fontSize: 19)),
              ),
            ),
            if (_state == AnswerState.wrongRetry)
              Padding(
                padding: const EdgeInsets.only(top: 12),
                child: SizedBox(
                  height: 56,
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _state = AnswerState.unanswered;
                        _controller.clear();
                      });
                    },
                    child: const Text('Thử lại',
                        style: TextStyle(fontSize: 19)),
                  ),
                ),
              ),
          ],
        );
      case QuestionType.match:
        return _buildMatch(q);
      case QuestionType.order:
        return _buildOrder(q);
      case QuestionType.dragUnit:
        return _buildDragUnit(q);
      case QuestionType.columnCalc:
        return _buildColumnCalc(q);
    }
  }

  bool get _locked =>
      _state == AnswerState.correct || _state == AnswerState.wrongFinal;

  Widget _submitButton(String? input) {
    return SizedBox(
      height: 56,
      child: ElevatedButton(
        onPressed: (_locked || input == null) ? null : () => _submit(input),
        child: const Text('Trả lời', style: TextStyle(fontSize: 19)),
      ),
    );
  }

  Widget _retryButton(VoidCallback onRetry) {
    if (_state != AnswerState.wrongRetry) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        height: 56,
        child: OutlinedButton(
          onPressed: () {
            setState(() {
              _state = AnswerState.unanswered;
              onRetry();
            });
          },
          child: const Text('Thử lại', style: TextStyle(fontSize: 19)),
        ),
      ),
    );
  }

  /// Màu từng cặp nối (theo chỉ số cột trái, ổn định suốt câu).
  static const _matchColors = [
    Color(0xFF1E88E5), // xanh dương
    Color(0xFFFB8C00), // cam
    Color(0xFF43A047), // xanh lá
    Color(0xFF8E24AA), // tím
    Color(0xFFD81B60), // hồng
    Color(0xFF00897B), // xanh ngọc
    Color(0xFF6D4C41), // nâu
    Color(0xFF3949AB), // chàm
  ];

  Color _matchColor(int left) =>
      _matchColors[left % _matchColors.length];

  /// Đo vị trí các hộp sau khi layout để vẽ đường nối. Chỉ setState
  /// khi đường thật sự đổi (tránh vòng lặp build).
  void _measureMatchLines() {
    if (!mounted) return;
    final stackBox =
        _matchStackKey.currentContext?.findRenderObject() as RenderBox?;
    if (stackBox == null || !stackBox.hasSize) return;
    final origin = stackBox.localToGlobal(Offset.zero);
    Offset? edge(GlobalKey? key, {required bool right}) {
      final box = key?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return null;
      final topLeft = box.localToGlobal(Offset.zero) - origin;
      return Offset(
        right ? topLeft.dx + box.size.width : topLeft.dx,
        topLeft.dy + box.size.height / 2,
      );
    }

    final lines = <MatchConnection>[];
    _matched.forEach((left, right) {
      final from = edge(_matchLeftKeys[left], right: true);
      final to = edge(_matchRightKeys[right], right: false);
      if (from != null && to != null) {
        lines.add(MatchConnection(
            from: from, to: to, color: _matchColor(left)));
      }
    });
    bool same(List<MatchConnection> a, List<MatchConnection> b) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i].from != b[i].from ||
            a[i].to != b[i].to ||
            a[i].color != b[i].color) {
          return false;
        }
      }
      return true;
    }

    if (!same(lines, _matchLines)) {
      setState(() => _matchLines = lines);
    }
  }

  /// Nối cặp: chạm cột trái rồi chạm cột phải, đường cong màu nối
  /// hai hộp. Chạm hộp đã nối để tháo cặp / đổi cặp. Hộp tự giãn
  /// theo chữ (không cắt chữ, một cỡ chữ duy nhất).
  Widget _buildMatch(Question q) {
    final pairs = q.pairs ?? const [];
    final complete = _matched.length == pairs.length && pairs.isNotEmpty;
    final input = complete
        ? [
            for (var i = 0; i < pairs.length; i++)
              '${pairs[i][0]}=${pairs[_matched[i]!][1]}',
          ].join('|')
        : null;
    // Đo lại vị trí hộp sau mỗi lần dựng (nối/tháo cặp, đổi cỡ màn).
    WidgetsBinding.instance
        .addPostFrameCallback((_) => _measureMatchLines());

    Widget cell({
      required GlobalKey key,
      required String text,
      required bool selected,
      required Color? pairColor,
      required VoidCallback onTap,
    }) {
      final borderColor = selected
          ? Colors.blue
          : (pairColor ?? Colors.grey.shade400);
      return Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          key: key,
          color: selected
              ? Colors.blue.shade100
              : (pairColor?.withOpacity(0.12) ?? Colors.white),
          borderRadius: BorderRadius.circular(14),
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: _locked ? null : onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 56),
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: borderColor,
                  width: selected || pairColor != null ? 2.5 : 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (pairColor != null)
                    Container(
                      width: 12,
                      height: 12,
                      margin: const EdgeInsets.only(right: 8),
                      decoration: BoxDecoration(
                        color: pairColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                  Flexible(
                    child: RichMathText(text, fontSize: 18),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    int? leftOfRight(int right) {
      for (final e in _matched.entries) {
        if (e.value == right) return e.key;
      }
      return null;
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Stack(
          key: _matchStackKey,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    children: [
                      for (var i = 0; i < pairs.length; i++)
                        cell(
                          key: _matchLeftKeys.putIfAbsent(
                              i, () => GlobalKey()),
                          text: pairs[i][0],
                          selected: _matchLeftSel == i,
                          pairColor: _matched.containsKey(i)
                              ? _matchColor(i)
                              : null,
                          onTap: () {
                            widget.onSelect?.call();
                            setState(() {
                              if (_matched.containsKey(i)) {
                                // Tháo cặp, chọn sẵn ô trái để nối lại.
                                _matched.remove(i);
                                _matchLeftSel = i;
                              } else {
                                _matchLeftSel =
                                    _matchLeftSel == i ? null : i;
                              }
                            });
                          },
                        ),
                    ],
                  ),
                ),
                // Khoảng giữa đủ rộng cho đường cong không đè chữ.
                const SizedBox(width: 44),
                Expanded(
                  child: Column(
                    children: [
                      for (final j in _matchRightOrder)
                        cell(
                          key: _matchRightKeys.putIfAbsent(
                              j, () => GlobalKey()),
                          text: pairs[j][1],
                          selected: false,
                          pairColor: leftOfRight(j) != null
                              ? _matchColor(leftOfRight(j)!)
                              : null,
                          onTap: () {
                            widget.onSelect?.call();
                            setState(() {
                              final left = _matchLeftSel;
                              final owner = leftOfRight(j);
                              if (left != null && owner != left) {
                                // Nối (kể cả giành ô phải từ cặp khác
                                // để đổi cặp nhanh).
                                if (owner != null) {
                                  _matched.remove(owner);
                                }
                                _matched[left] = j;
                                _matchLeftSel = null;
                              } else if (owner != null) {
                                // Chạm ô phải đã nối: tháo cặp, chọn
                                // sẵn ô trái của cặp đó.
                                _matched.remove(owner);
                                _matchLeftSel = owner;
                              }
                            });
                          },
                        ),
                    ],
                  ),
                ),
              ],
            ),
            Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(
                  painter: MatchLinesPainter(_matchLines),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        _submitButton(input),
        _retryButton(() {
          _matched.clear();
          _matchLeftSel = null;
        }),
      ],
    );
  }

  /// Sắp xếp: chạm các mục theo thứ tự đúng, hiện số 1, 2, 3...
  Widget _buildOrder(Question q) {
    final items = q.items ?? const [];
    final complete = _orderPicked.length == items.length && items.isNotEmpty;
    final input = complete
        ? _orderPicked.map((i) => items[i]).join('|')
        : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final i in _orderDisplay)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: SizedBox(
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _orderPicked.contains(i)
                      ? Colors.blue.shade100
                      : Colors.white,
                  foregroundColor: Colors.black87,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide(
                      color: _orderPicked.contains(i)
                          ? Colors.blue
                          : Colors.grey.shade400,
                      width: _orderPicked.contains(i) ? 2.5 : 1,
                    ),
                  ),
                ),
                onPressed: _locked
                    ? null
                    : () {
                        widget.onSelect?.call();
                        setState(() {
                          if (_orderPicked.contains(i)) {
                            _orderPicked.remove(i);
                          } else {
                            _orderPicked.add(i);
                          }
                        });
                      },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (_orderPicked.contains(i))
                      Container(
                        width: 24,
                        height: 24,
                        margin: const EdgeInsets.only(right: 8),
                        decoration: const BoxDecoration(
                          color: Colors.blue,
                          shape: BoxShape.circle,
                        ),
                        alignment: Alignment.center,
                        child: Text('${_orderPicked.indexOf(i) + 1}',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.bold)),
                      ),
                    Flexible(child: RichMathText(items[i], fontSize: 18)),
                  ],
                ),
              ),
            ),
          ),
        const SizedBox(height: 6),
        _submitButton(input),
        _retryButton(() => _orderPicked.clear()),
      ],
    );
  }

  /// Kéo thả đơn vị (bản chạm chọn): chạm ô trống rồi chạm đơn vị.
  Widget _buildDragUnit(Question q) {
    final parts = q.prompt.split('___');
    final complete =
        _unitPicks.isNotEmpty && _unitPicks.every((u) => u != null);
    final input = complete ? _unitPicks.join('|') : null;
    final spans = <InlineSpan>[];
    for (var i = 0; i < parts.length; i++) {
      spans.add(TextSpan(text: parts[i]));
      if (i < _unitPicks.length) {
        final picked = _unitPicks[i];
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: GestureDetector(
            onTap: _locked
                ? null
                : () {
                    widget.onSelect?.call();
                    setState(() => _unitFocus = i);
                  },
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 4),
              padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: _unitFocus == i
                    ? Colors.blue.shade100
                    : Colors.amber.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: _unitFocus == i ? Colors.blue : Colors.amber.shade700,
                  width: _unitFocus == i ? 2.5 : 1.5,
                ),
              ),
              child: Text(
                picked ?? ' ? ',
                style: const TextStyle(
                    fontSize: 19, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        RichText(
          text: TextSpan(
            style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: Colors.black87),
            children: spans,
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (final u in q.bank ?? const <String>[])
              ChoiceChip(
                label: Text(u, style: const TextStyle(fontSize: 18)),
                selected: _unitFocus != null &&
                    _unitPicks[_unitFocus!] == u,
                onSelected: _locked || _unitFocus == null
                    ? null
                    : (_) {
                        widget.onSelect?.call();
                        setState(() => _unitPicks[_unitFocus!] = u);
                      },
              ),
          ],
        ),
        const SizedBox(height: 16),
        _submitButton(input),
        _retryButton(() {
          for (var i = 0; i < _unitPicks.length; i++) {
            _unitPicks[i] = null;
          }
          _unitFocus = null;
        }),
      ],
    );
  }

  /// Đặt tính cột dọc: hiện phép tính hàng dọc + ô nhập kết quả.
  Widget _buildColumnCalc(Question q) {
    final col = q.column ?? const {};
    final a = '${col['a'] ?? ''}';
    final b = '${col['b'] ?? ''}';
    final op = '${col['op'] ?? '+'}';
    const style = TextStyle(fontSize: 30, fontWeight: FontWeight.bold);
    // Anh chốt 19/12/2026: nhân/chia cho bé luyện giấy, app chỉ
    // ghi ngang a × b / a : b, không khung đặt tính dọc. Cộng/trừ
    // giữ khung đặt tính căn dấu phẩy cho dễ nhìn.
    final horizontal = op == '×' || op == ':';
    final (aAligned, bAligned, aZeros, bZeros) =
        alignColumnNumbers(a, b);
    Widget alignedText(String aligned, int zeros) => Text.rich(
          TextSpan(children: [
            TextSpan(text: aligned, style: style),
            if (zeros > 0)
              TextSpan(
                text: '0' * zeros,
                style: style.copyWith(color: Colors.grey.shade500),
              ),
          ]),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: Colors.grey.shade400, width: 1.5),
            ),
            child: horizontal
                ? Text('$a $op $b = ?', style: style)
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      alignedText(aAligned, aZeros),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(op, style: style),
                          const SizedBox(width: 14),
                          alignedText(bAligned, bZeros),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Container(
                          height: 3, width: 130, color: Colors.black87),
                      const SizedBox(height: 6),
                      const Text('?', style: style),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          enabled: !_locked,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: [
            FilteringTextInputFormatter.allow(RegExp(r'[0-9,.\s/]')),
          ],
          style: const TextStyle(fontSize: 22),
          decoration: InputDecoration(
            hintText: 'Nhập kết quả...',
            suffixText: q.unit,
            border: const OutlineInputBorder(),
          ),
          onSubmitted: (_) => _submit(_controller.text),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        _submitButton(_controller.text.isEmpty ? null : _controller.text),
        _retryButton(() => _controller.clear()),
      ],
    );
  }

  /// Đ/S 3 ý: mỗi ý một hàng, bé chọn Đúng hoặc Sai cho từng ý,
  /// chọn đủ cả 3 mới bấm Trả lời được. Đúng cả 3 mới được điểm.
  /// Chốt xong mới hiện dấu đúng/sai từng ý (lần thử lại chỉ hiện
  /// gợi ý như các dạng khác, không lộ ý nào sai).
  Widget _buildTrueFalse3(Question q) {
    final statements = q.statements ?? const <String>[];
    final complete =
        statements.length == 3 && _tf3Picks.every((p) => p != null);
    final input = complete
        ? _tf3Picks.map((p) => p! ? 'Đ' : 'S').join('|')
        : null;
    final settled = _state == AnswerState.correct ||
        _state == AnswerState.wrongFinal;
    final expected = q.answerBools;
    Widget toggle(int i, bool value, String label, Color color) {
      final selected = _tf3Picks[i] == value;
      final isExpected = settled && expected != null && expected[i] == value;
      return Expanded(
        child: SizedBox(
          height: 52,
          child: ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: selected
                  ? color.withOpacity(0.25)
                  : Colors.white,
              foregroundColor: Colors.black87,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(
                  color: isExpected
                      ? Colors.green
                      : (selected ? color : Colors.grey.shade400),
                  width: isExpected || selected ? 2.5 : 1,
                ),
              ),
            ),
            onPressed: _locked
                ? null
                : () {
                    widget.onSelect?.call();
                    setState(() => _tf3Picks[i] = value);
                  },
            child: Text(
              label,
              style: TextStyle(
                fontSize: 18,
                fontWeight:
                    selected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < statements.length; i++) ...[
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: settled && expected != null
                    ? (_tf3Picks[i] == expected[i]
                        ? Colors.green
                        : Colors.deepOrange)
                    : Colors.grey.shade400,
                width: settled ? 2 : 1,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: RichMathText(
                        '${i + 1}. ${statements[i]}',
                        fontSize: 18,
                      ),
                    ),
                    if (settled && expected != null)
                      Icon(
                        _tf3Picks[i] == expected[i]
                            ? Icons.check_circle
                            : Icons.cancel,
                        color: _tf3Picks[i] == expected[i]
                            ? Colors.green
                            : Colors.deepOrange,
                        size: 26,
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    toggle(i, true, 'Đúng', Colors.green),
                    const SizedBox(width: 10),
                    toggle(i, false, 'Sai', Colors.deepOrange),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],
        _submitButton(input),
        // Thử lại: giữ nguyên lựa chọn để bé sửa ý mình nghĩ sai.
        _retryButton(() {}),
      ],
    );
  }

  Widget _boolButton(String label, Color color) {
    final locked = _state == AnswerState.correct ||
        _state == AnswerState.wrongFinal;
    final isSelected = _selected == label;
    final isAnswer = widget.question.answerText == label;
    Color? bg;
    if (_state == AnswerState.correct && isSelected) {
      bg = Colors.green.shade100;
    } else if (_state == AnswerState.wrongFinal && isSelected) {
      bg = Colors.orange.shade100;
    } else if (_state == AnswerState.wrongFinal && isAnswer) {
      bg = Colors.green.shade100;
    }
    return SizedBox(
      height: 56,
      child: ElevatedButton(
        style: ElevatedButton.styleFrom(
          backgroundColor: bg,
          foregroundColor: Colors.black87,
        ),
        onPressed: locked
            ? null
            : () {
                widget.onSelect?.call();
                _selected = label;
                _submit(label);
              },
        child: Text(label, style: const TextStyle(fontSize: 19)),
      ),
    );
  }
}
