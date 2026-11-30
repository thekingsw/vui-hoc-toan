import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../services/minigame_logic.dart';
import '../../services/quest_logic.dart';
import 'mini_widgets.dart';

/// Màn kết quả mini game (F6.5): ghi kỷ lục + nhận xu (tối đa 3 lượt
/// có xu/ngày, khóa `mini:$date:$n`) rồi hiện [MiniResultView].
class MiniResultScreen extends ConsumerStatefulWidget {
  const MiniResultScreen({
    super.key,
    required this.gameId,
    required this.correct,
    required this.total,
    required this.recordScore,
    required this.onReplay,
    this.timedOutMessage,
  });

  /// 'fishing' hoặc 'cannon'.
  final String gameId;

  /// Số đúng / tổng để hiện «Con trả lời đúng X/Y!».
  final int correct;
  final int total;

  /// Điểm ghi vào minigame_stats.best_score (cá: số vòng sạch /5;
  /// đại bác: số câu đúng).
  final int recordScore;

  /// Bấm «Chơi lại»: màn cha đẩy lại màn trò mới.
  final VoidCallback onReplay;

  final String? timedOutMessage;

  @override
  ConsumerState<MiniResultScreen> createState() => _MiniResultScreenState();
}

class _MiniResultScreenState extends ConsumerState<MiniResultScreen> {
  int _coinsEarned = 0;
  bool _isNewRecord = false;
  bool _settled = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _settle());
  }

  Future<void> _settle() async {
    if (_settled) return;
    _settled = true;
    final db = ref.read(databaseProvider);
    final sound = ref.read(soundServiceProvider);
    // Kỷ lục.
    final newRecord =
        await db.recordMinigamePlay(widget.gameId, widget.recordScore);
    // Xu: 5 xu/lượt, tối đa 3 lượt có xu mỗi ngày.
    final date = todayString(DateTime.now());
    final claimedToday = await db.countRewards(miniDayPrefix(date));
    var coins = 0;
    if (canClaimMiniCoin(claimedToday)) {
      final ok = await db.claimReward(
          miniRewardKey(date, claimedToday + 1), miniCoinReward);
      if (ok) coins = miniCoinReward;
    }
    if (!mounted) return;
    if (newRecord) sound.playStar();
    if (coins > 0) sound.playCoin();
    setState(() {
      _isNewRecord = newRecord;
      _coinsEarned = coins;
    });
    ref.read(progressRefreshProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    final ratio = widget.total <= 0 ? 0.0 : widget.correct / widget.total;
    return Scaffold(
      backgroundColor: const Color(0xFFB3E5FC),
      body: SafeArea(
        child: Center(
          child: MiniResultView(
            correct: widget.correct,
            total: widget.total,
            praise: miniPraiseFor(ratio),
            coinsEarned: _coinsEarned,
            isNewRecord: _isNewRecord,
            timedOutMessage: widget.timedOutMessage,
            onReplay: widget.onReplay,
            onBack: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }
}
