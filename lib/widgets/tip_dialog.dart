// Popup "Tip of the day" — hiện 1 lần mỗi lần mở app, sau splash.
//
// - 1–3 tip, nút Trước/Sau + chấm trang.
// - MỘT đồng hồ tổng cho cả popup (theo cấu hình phụ huynh):
//   chạy liên tục bất kể bé chuyển trang Trước/Sau. Nút đóng
//   hiện đếm ngược và chỉ bật khi đồng hồ tổng hết giờ; nút
//   back cũng bị chặn tới lúc đó. Cấu hình 0 giây thì đóng ngay.
// - Hình minh họa vẽ bằng code qua FigureView (kind đã có sẵn).
// - Không dùng emoji làm icon.

import 'dart:async';

import 'package:flutter/material.dart';

import '../data/island_catalog.dart';
import '../models/question.dart';
import '../services/database_service.dart';
import '../services/review_logic.dart';
import '../services/scoring.dart';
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

/// Kỹ năng đã mở khóa của bé: kỹ năng có câu hỏi trong các đảo
/// đã mở (đảo đầu luôn mở; đảo sau mở khi đảo trước ≥1 sao hoặc
/// phụ huynh mở tay — đúng luật [isIslandUnlocked] ở bản đồ).
/// Tip chỉ hiện cho các kỹ năng này (anh chốt 08/12/2026).
Future<Set<String>> unlockedTipSkills({
  required AppDatabase db,
  required int grade,
  required Map<String, IslandData> islands,
}) async {
  final order = islandOrderIdsForGrade(grade);
  final progress = await db.allIslandProgress();
  final bestStars = <String, int>{
    for (final id in order) id: progress[id]?.bestStars ?? 0,
  };
  final parentUnlocked = <String>{
    for (final id in order)
      if (progress[id]?.unlockedByParent ?? false) id,
  };
  final skills = <String>{};
  for (var i = 0; i < order.length; i++) {
    if (!isIslandUnlocked(i, bestStars, parentUnlocked, order)) continue;
    final island = islands[order[i]];
    if (island == null) continue;
    for (final q in island.questions) {
      for (final tag in q.tags) {
        skills.add(skillForTag(tag));
      }
    }
  }
  return skills;
}

/// Đọc tip + kỹ năng yếu của bé rồi hiện popup nếu có tip để hiện.
/// Trả về true nếu đã hiện popup. Im lặng bỏ qua khi không có tip
/// (chưa sync / đã hiện hết tip trong 7 ngày qua / chưa mở khóa
/// kỹ năng nào có tip).
Future<bool> maybeShowDailyTips({
  required BuildContext context,
  required AppDatabase db,
  required int grade,
  required Map<String, IslandData> islands,
}) async {
  if (_shownThisSession) return false;
  final all = await db.loadTips(grade: grade);
  if (all.isEmpty) return false;
  final stats = await db.skillStats();
  final weakest = weakestSkill(stats);
  final shownRecent = await db.recentShownTipIds();
  final allowedSkills =
      await unlockedTipSkills(db: db, grade: grade, islands: islands);
  final tips = pickDailyTips(
    all: all,
    grade: grade,
    weakestSkill: weakest?.skill,
    shownRecentIds: shownRecent,
    allowedSkills: allowedSkills,
  );
  if (tips.isEmpty) return false;
  // Đọc cấu hình thời gian chờ ngay lúc hiện popup (phụ huynh có
  // thể vừa đổi trong Góc phụ huynh ở phiên trước).
  final configuredReadSeconds = await db.tipReadSeconds();
  _shownThisSession = true;
  if (!context.mounted) return false;
  await showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => DailyTipDialog(
      tips: tips,
      configuredReadSeconds: configuredReadSeconds,
    ),
  );
  await db.markTipsShown(tips.map((t) => t.id));
  return true;
}

/// Popup tip — stateful vì MỘT đồng hồ tổng đếm ngược cho cả
/// popup. Chuyển trang Trước/Sau không dừng, không chạy lại và
/// không đổi đồng hồ này.
class DailyTipDialog extends StatefulWidget {
  const DailyTipDialog({
    super.key,
    required this.tips,
    this.configuredReadSeconds = tipReadSecondsAuto,
  });

  final List<DailyTip> tips;

  /// Cấu hình phụ huynh: -1 tự động, 0 không chờ, >0 cố định giây.
  final int configuredReadSeconds;

  @override
  State<DailyTipDialog> createState() => _DailyTipDialogState();
}

class _DailyTipDialogState extends State<DailyTipDialog> {
  int _index = 0;
  int _remaining = 0;
  Timer? _timer;

  bool get _canClose => _remaining <= 0;

  @override
  void initState() {
    super.initState();
    _remaining = tipPopupReadSeconds(
      tips: widget.tips,
      configuredSeconds: widget.configuredReadSeconds,
    );
    if (_remaining > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (!mounted) return;
        setState(() {
          _remaining -= 1;
          if (_remaining <= 0) {
            _remaining = 0;
            _timer?.cancel();
          }
        });
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _goTo(int index) {
    if (index < 0 || index >= widget.tips.length) return;
    // Chỉ đổi trang; đồng hồ tổng vẫn chạy liên tục.
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
    final closeLabel = _canClose ? 'Đóng' : 'Đóng ($_remaining giây)';
    return PopScope(
      canPop: _canClose,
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
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: _index < widget.tips.length - 1
                            ? () => _goTo(_index + 1)
                            : null,
                        icon: const Icon(Icons.chevron_right),
                        label: const Text('Sau'),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(0, 48),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                FilledButton(
                  key: const ValueKey('tip-close-button'),
                  onPressed:
                      _canClose ? () => Navigator.of(context).pop() : null,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(0, 48),
                  ),
                  child: Text(closeLabel),
                ),
                if (!_canClose) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Đọc các mẹo nhé, nút đóng sẽ mở khi hết giờ!',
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
