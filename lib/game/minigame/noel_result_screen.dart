import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/app_providers.dart';
import '../../services/minigame_logic.dart';
import '../../services/quest_logic.dart';
import 'mini_widgets.dart';
import 'noel_logic.dart';

/// Màn kết quả «Châu rơi Noel»: ghi kỷ lục số câu đúng vào
/// minigame_stats (game id `noel_ornament`) + nhận xu theo luật
/// riêng của trò này (mỗi 5 câu đúng = 1 xu, trần 50 xu/ngày,
/// khóa `noel:$date:$n`) rồi hiện [MiniResultView] dùng chung.
/// KHÔNG ghi logAnswer/skill_stats — phép tính phạm vi 20 là ôn
/// thuộc lòng, không tính vào thống kê kỹ năng lớp 3/5.
class NoelResultScreen extends ConsumerStatefulWidget {
  const NoelResultScreen({
    super.key,
    required this.correct,
    required this.total,
  });

  /// Số câu đúng / tổng số quả châu đã rơi trong lượt.
  final int correct;
  final int total;

  @override
  ConsumerState<NoelResultScreen> createState() => _NoelResultScreenState();
}

class _NoelResultScreenState extends ConsumerState<NoelResultScreen> {
  int _coinsEarned = 0;
  bool _isNewRecord = false;
  bool _leveledUp = false;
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
    // Kỷ lục: số câu đúng cao nhất trong một lượt.
    final newRecord =
        await db.recordMinigamePlay(noelGameId, widget.correct);
    // Xu: mỗi 5 câu đúng = 1 xu, trần 50 xu/ngày, khóa theo từng xu.
    final date = todayString(DateTime.now());
    final claimedToday = await db.countRewards(noelDayPrefix(date));
    final earned = noelCoinsForCorrect(widget.correct);
    final payable = earned < noelCoinsRemaining(claimedToday)
        ? earned
        : noelCoinsRemaining(claimedToday);
    var coins = 0;
    for (var i = 0; i < payable; i++) {
      final ok = await db.claimReward(
          noelRewardKey(date, claimedToday + i + 1), 1);
      if (ok) coins++;
    }
    // Độ khó tăng dần: đủ 5 ván liên tục đạt ≥ 5 xu thì lên 1 bậc
    // (châu rơi nhanh hơn). Tính theo xu đáng được của ván (earned)
    // để chạm trần ngày không làm gãy chuỗi của bé chơi giỏi.
    final diff = await db.minigameDifficultyState(noelGameId);
    final next = nextNoelDifficulty(
      NoelDifficultyState(streak: diff.streak, level: diff.level),
      earned,
    );
    await db.saveMinigameDifficultyState(
        noelGameId, next.state.streak, next.state.level);
    if (!mounted) return;
    if (newRecord) sound.playStar();
    if (coins > 0) sound.playCoin();
    setState(() {
      _isNewRecord = newRecord;
      _coinsEarned = coins;
      _leveledUp = next.leveledUp;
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
            extraMessage: _leveledUp
                ? 'Giỏi quá! Ván sau châu rơi nhanh hơn một chút nhé!'
                : null,
            onBack: () => Navigator.of(context).pop(),
          ),
        ),
      ),
    );
  }
}
