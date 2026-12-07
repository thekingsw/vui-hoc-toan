// Popup "Tip of the day" — hiện 1 lần mỗi lần mở app, sau splash.
//
// - PageView 1–3 tip, nút Trước/Sau + chấm trang.
// - Không cho tắt ngay: mỗi tip có đồng hồ đọc ước tính
//   [readSecondsFor]; nút đóng chỉ bật khi đã đọc hết mọi tip
//   (hiện đếm ngược trên nút). Nút back cũng bị chặn tới lúc đó.
// - Hình minh họa vẽ bằng code qua FigureView (kind đã có sẵn).
// - Không dùng emoji làm icon.

import 'dart:async';

import 'package:flutter/material.dart';

import '../services/database_service.dart';
import '../services/review_logic.dart';
import '../services/skill_logic.dart';
import '../services/tip_logic.dart';
import '../theme/game_theme.dart';
import 'figure_view.dart';

/// Cờ phiên: popup chỉ hiện 1 lần mỗi lần mở app (process sống
/// thì cờ giữ nguyên; mở app lại thì cờ về false).
bool _shownThisSession = false;

/// Chỉ dùng trong test: đặt lại cờ phiên.
void resetTipPopupSessionForTest() {
  _shownThisSession = false;
}

/// Đọc tip + kỹ năng yếu của bé rồi hiện popup nếu có tip để hiện.
/// Trả về true nếu đã hiện popup. Im lặng bỏ qua khi không có tip
/// (chưa sync / đã hiện hết tip trong 7 ngày qua).
Future<bool> maybeShowDailyTips({
  required BuildContext context,
  required AppDatabase db,
  required int grade,
}) async {
  if (_shownThisSession) return false;
  final all = await db.loadTips(grade: grade);
  if (all.isEmpty) return false;
  final stats = await db.skillStats();
  final weakest = weakestSkill(stats);
  final shownRecent = await db.recentShownTipIds();
  final tips = pickDailyTips(
    all: all,
    grade: grade,
    weakestSkill: weakest?.skill,
    shownRecentIds: shownRecent,
  );
  if (tips.isEmpty) return false;
  _shownThisSession = true;
  if (!context.mounted) return false;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => DailyTipDialog(tips: tips),
  );
  await db.markTipsShown(tips.map((t) => t.id));
  return true;
}

/// Popup tip — stateful vì đồng hồ đọc chạy theo từng trang.
class DailyTipDialog extends StatefulWidget {
  const DailyTipDialog({super.key, required this.tips});

  final List<DailyTip> tips;

  @override
  State<DailyTipDialog> createState() => _DailyTipDialogState();
}

class _DailyTipDialogState extends State<DailyTipDialog> {
  int _index = 0;

  /// Các trang đã đọc hết giờ.
  final _done = <int>{};
  int _remaining = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _remaining = readSecondsFor(widget.tips[0].body);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining <= 1) {
        _timer?.cancel();
        setState(() {
          _remaining = 0;
          _done.add(_index);
        });
      } else {
        setState(() => _remaining -= 1);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimerFor(int index) {
    _timer?.cancel();
    if (_done.contains(index)) {
      _remaining = 0;
      return;
    }
    _remaining = readSecondsFor(widget.tips[index].body);
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      if (_remaining <= 1) {
        _timer?.cancel();
        setState(() {
          _remaining = 0;
          _done.add(_index);
        });
      } else {
        setState(() => _remaining -= 1);
      }
    });
  }

  bool get _allDone => _done.length >= widget.tips.length;

  void _goTo(int index) {
    if (index < 0 || index >= widget.tips.length) return;
    setState(() => _index = index);
    _startTimerFor(index);
  }

  @override
  Widget build(BuildContext context) {
    final closeLabel =
        _allDone ? 'Đóng' : 'Đóng ($_remaining giây)';
    return PopScope(
      canPop: _allDone,
      child: Dialog(
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.lightbulb, color: Colors.amber, size: 26),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        'Mẹo hay hôm nay',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: GameColors.seaLight,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        '${_index + 1}/${widget.tips.length}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Flexible(
                  child: SingleChildScrollView(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 220),
                      child: _TipPage(
                        key: ValueKey(_index),
                        tip: widget.tips[_index],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < widget.tips.length; i++)
                      Container(
                        width: 8,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: i == _index
                              ? GameColors.accent
                              : Colors.grey.shade300,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _index > 0 ? () => _goTo(_index - 1) : null,
                        icon: const Icon(Icons.chevron_left),
                        label: const Text('Trước'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (_index < widget.tips.length - 1)
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () => _goTo(_index + 1),
                          icon: const Icon(Icons.chevron_right),
                          label: const Text('Sau'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                        ),
                      )
                    else
                      Expanded(
                        child: FilledButton(
                          onPressed: _allDone
                              ? () => Navigator.of(context).pop()
                              : null,
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 48),
                          ),
                          child: Text(closeLabel),
                        ),
                      ),
                  ],
                ),
                if (!_allDone) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Đọc hết mẹo này để mở nút đóng nhé!',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TipPage extends StatelessWidget {
  const _TipPage({super.key, required this.tip});

  final DailyTip tip;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: GameColors.seaLight,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            prettySkillName(tip.skill),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          tip.title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(
          tip.body,
          style: const TextStyle(fontSize: 16, height: 1.5),
        ),
        if (tip.figure != null) ...[
          const SizedBox(height: 4),
          FigureView(figure: tip.figure!),
        ],
      ],
    );
  }
}
