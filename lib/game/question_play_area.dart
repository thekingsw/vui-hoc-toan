import 'package:flutter/material.dart';
import '../models/question.dart';
import '../providers/app_providers.dart';
import '../services/practice_flow_logic.dart';
import '../theme/game_theme.dart';
import '../widgets/fraction_view.dart';
import '../widgets/question_view.dart';
import '../widgets/speech_bubble.dart';
import 'chest_widget.dart';
import 'effects/boat_progress.dart';
import 'effects/coin_fly.dart';
import 'effects/combo_badge.dart';
import 'effects/confetti_burst.dart';
import 'effects/session_progress.dart';
import 'effects/shake_widget.dart';
import 'mascot/emote_effects.dart';
import 'minigame/mini_widgets.dart';

/// Khu vực chơi 1 câu hỏi với đầy đủ hiệu ứng (SPEC giao diện mục 6):
/// đường thuyền, combo, pháo giấy, rung khi sai, khung thoại linh vật.
/// Dùng chung cho Luyện tập và Thử thách; màn cha lo chọn câu + kết thúc.
///
/// Đợt A+B (game feel): combo leo thang (3 = sao lấp lánh, 5 = rương
/// bất ngờ 1 lần/lượt, 8 = mốc ăn mừng lớn qua [onComboMilestone]),
/// thanh tiến trình endowed + chữ cổ vũ 2 câu cuối, câu quyết định
/// ([isFinalQuestion]) viền vàng + pháo hoa lớn khi đúng.
class QuestionPlayArea extends StatefulWidget {
  const QuestionPlayArea({
    super.key,
    required this.question,
    required this.totalQuestions,
    required this.allowRetry,
    required this.reduceEffects,
    required this.onAnswered,
    required this.onSettled,
    this.onCombo,
    this.onComboMilestone,
    this.onComboChestTap,
    this.isFinalQuestion = false,
    this.onTapAnswer,
    this.allowSkip = false,
    this.onSkip,
    this.coins = 0,
    this.coinFlyKey = 0,
  });

  final Question question;
  final int totalQuestions;
  final bool allowRetry;
  final bool reduceEffects;
  final void Function(bool correct, String userInput) onAnswered;
  final VoidCallback onSettled;

  /// Cho phép bỏ qua câu hiện tại (công tắc phụ huynh, DB v13):
  /// hiện nút «Câu tiếp»; bấm thì gọi [onSkip] — KHÔNG gọi
  /// [onAnswered] nên không ghi log, không tính sai.
  final bool allowSkip;
  final VoidCallback? onSkip;

  /// Gọi khi combo đạt từ 3 trở lên (để phát tiếng combo).
  final void Function(int combo)? onCombo;

  /// Gọi đúng tại các mốc combo leo thang 3/5/8 (để màn cha phát
  /// âm/rung/phản ứng linh vật; mốc 8 = ăn mừng lớn).
  final void Function(int combo)? onComboMilestone;

  /// Bé chạm mở rương bất ngờ ở combo 5: màn cha nhận xu qua
  /// claimReward với khóa duy nhất theo [sessionId] của lượt này
  /// và trả về số xu nhận được (0 nếu không nhận được). Null =
  /// không hiện rương (vd màn thi thử).
  final Future<int> Function(String sessionId)? onComboChestTap;

  /// Câu quyết định (câu cuối lượt Thử thách): viền vàng quanh
  /// vùng câu hỏi, đúng thì pháo hoa lớn.
  final bool isFinalQuestion;

  /// Gọi khi bé chạm chọn đáp án (để phát tiếng chạm).
  final VoidCallback? onTapAnswer;

  /// Số xu hiện có (hiện ở góc) và khóa kích hoạt hiệu ứng xu bay.
  final int coins;
  final int coinFlyKey;

  @override
  State<QuestionPlayArea> createState() => _QuestionPlayAreaState();
}

class _QuestionPlayAreaState extends State<QuestionPlayArea>
    with TickerProviderStateMixin {
  static const _praises = ['Giỏi quá!', 'Đúng rồi, giỏi quá! 🎉', 'Tuyệt vời!'];

  int _boatDone = 0;
  int _combo = 0;
  int _shakeKey = 0;
  int _confettiKey = 0;
  int _praiseIndex = 0;
  int _wrongCount = 0;
  bool _settled = false;
  bool _lastCorrect = false;
  String _bubble = 'Cố lên nào!';
  MascotMood _mood = MascotMood.neutral;

  // Đợt A+B: tiến trình lượt + combo leo thang.
  int _answeredCount = 0;
  late final String _sessionId;
  late final AnimationController _sparkleCtrl;
  late final AnimationController _fireworkCtrl;
  bool _chestShown = false;
  bool _chestOpened = false;
  bool _chestOpening = false;
  int _chestCoins = 0;
  int _chestCoinFlyKey = 0;

  @override
  void initState() {
    super.initState();
    _sessionId = '${DateTime.now().millisecondsSinceEpoch}';
    _sparkleCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1600));
    _fireworkCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 700));
  }

  @override
  void dispose() {
    _sparkleCtrl.dispose();
    _fireworkCtrl.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(QuestionPlayArea old) {
    super.didUpdateWidget(old);
    if (old.question.id != widget.question.id) {
      _wrongCount = 0;
      _settled = false;
      _lastCorrect = false;
      _bubble = 'Cố lên nào!';
      _mood = MascotMood.neutral;
      _answeredCount++;
    }
  }

  void _handleAnswered(bool correct, String input) {
    final q = widget.question;
    setState(() {
      if (correct) {
        // Luật điểm lần đầu (13/12/2026): đúng sau khi đã sai/thử lại
        // vẫn được khen + qua câu, nhưng không tăng combo (combo kéo
        // theo rương xu ở mốc 5) — chỉ đúng ngay lần đầu mới tính.
        final firstAttempt = _wrongCount == 0;
        if (firstAttempt) {
          _combo++;
          if (_combo >= 3) widget.onCombo?.call(_combo);
          final milestone = comboMilestoneReached(_combo);
          if (milestone != null) {
            widget.onComboMilestone?.call(milestone);
            if (!widget.reduceEffects && milestone == 3) {
              _sparkleCtrl.forward(from: 0);
            }
            if (milestone == 5 &&
                widget.onComboChestTap != null &&
                !_chestShown) {
              _chestShown = true;
            }
          }
        }
        if (widget.isFinalQuestion && !widget.reduceEffects) {
          _fireworkCtrl.forward(from: 0);
        }
        _boatDone++;
        _confettiKey++;
        _settled = true;
        _lastCorrect = true;
        _bubble = _praises[_praiseIndex++ % _praises.length];
        _mood = MascotMood.happy;
      } else {
        _combo = 0;
        _shakeKey++;
        _mood = MascotMood.sad;
        if (widget.allowRetry && _wrongCount == 0) {
          _bubble =
              'Gần đúng rồi! Gợi ý: ${q.hint ?? 'Đọc kĩ đề rồi tính lại nào.'}';
        } else {
          _settled = true;
          _lastCorrect = false;
          _bubble = 'Mình cùng xem nhé…';
        }
        _wrongCount++;
      }
    });
    widget.onAnswered(correct, input);
  }

  Future<void> _openChest() async {
    if (_chestOpening || _chestOpened) return;
    _chestOpening = true;
    final coins = await widget.onComboChestTap!(_sessionId);
    if (!mounted) return;
    setState(() {
      _chestOpened = true;
      _chestCoins = coins;
      if (coins > 0 && !widget.reduceEffects) _chestCoinFlyKey++;
    });
  }

  int get _progressDone {
    final done = _answeredCount + (_settled ? 1 : 0);
    return done.clamp(0, widget.totalQuestions);
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.question;
    return Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: BoatProgress(
                      total: widget.totalQuestions, done: _boatDone),
                ),
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF8E1),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: GameColors.accent),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CoinWidget(size: 16),
                      const SizedBox(width: 4),
                      Text(
                        '${widget.coins}',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            SessionProgressBar(
                done: _progressDone, total: widget.totalQuestions),
            ComboBadge(combo: _combo),
            Stack(
              alignment: Alignment.centerLeft,
              clipBehavior: Clip.none,
              children: [
                SpeechBubble(mood: _mood, text: _bubble),
                if (!widget.reduceEffects)
                  Positioned(
                    left: 0,
                    top: -10,
                    child: AnimatedBuilder(
                      animation: _sparkleCtrl,
                      builder: (_, __) => _sparkleCtrl.isAnimating
                          ? SparkleStars(u: _sparkleCtrl.value, size: 120)
                          : const SizedBox.shrink(),
                    ),
                  ),
              ],
            ),
            if (_chestShown) ...[
              const SizedBox(height: 8),
              _comboChest(),
            ],
            const SizedBox(height: 12),
            ShakeWidget(
              shakeKey: _shakeKey,
              enabled: !widget.reduceEffects,
              child: Container(
                decoration: widget.isFinalQuestion
                    ? BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                            color: const Color(0xFFFFCA28), width: 3),
                      )
                    : null,
                padding: widget.isFinalQuestion
                    ? const EdgeInsets.all(8)
                    : EdgeInsets.zero,
                child: QuestionView(
                  key: ValueKey(q.id),
                  question: q,
                  allowRetry: widget.allowRetry,
                  hideFeedback: true,
                  onAnswered: _handleAnswered,
                  onSettled: widget.onSettled,
                  onSelect: widget.onTapAnswer,
                ),
              ),
            ),
            if (widget.allowSkip && !_settled) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: OutlinedButton.icon(
                  onPressed: widget.onSkip,
                  icon: const Icon(Icons.skip_next),
                  label: const Text(
                    'Câu tiếp',
                    style: TextStyle(fontSize: 18),
                  ),
                ),
              ),
            ],
            if (_settled && !_lastCorrect) ...[
              const SizedBox(height: 12),
              _infoBox(
                'Đáp án đúng là: ${q.answerDisplay}${q.unit != null ? ' ${q.unit}' : ''}. Đừng buồn, mình học từ câu này nhé!',
                GameColors.wrongSoft,
              ),
            ],
            if (_settled && q.explanation != null) ...[
              const SizedBox(height: 12),
              _infoBox('Lời giải: ${q.explanation}', Colors.blueGrey),
            ],
          ],
        ),
        if (_confettiKey > 0)
          Positioned.fill(
            child: ConfettiBurst(
              key: ValueKey(_confettiKey),
              enabled: !widget.reduceEffects,
            ),
          ),
        if (widget.coinFlyKey > 0)
          Positioned.fill(
            child: CoinFly(
              key: ValueKey(widget.coinFlyKey),
              enabled: !widget.reduceEffects,
            ),
          ),
        if (_chestCoinFlyKey > 0)
          Positioned.fill(
            child: CoinFly(
              key: ValueKey('chest-$_chestCoinFlyKey'),
              enabled: !widget.reduceEffects,
            ),
          ),
        if (widget.isFinalQuestion && !widget.reduceEffects)
          Positioned.fill(
            child: AnimatedBuilder(
              animation: _fireworkCtrl,
              builder: (_, __) {
                if (!_fireworkCtrl.isAnimating) {
                  return const SizedBox.shrink();
                }
                return LayoutBuilder(
                  builder: (context, constraints) {
                    final size = constraints.maxWidth < constraints.maxHeight
                        ? constraints.maxWidth
                        : constraints.maxHeight;
                    return Center(
                      child: FireworkBurst(
                          u: _fireworkCtrl.value, size: size),
                    );
                  },
                );
              },
            ),
          ),
      ],
    );
  }

  /// Rương bất ngờ ở combo 5: chạm để mở, nhận 3–5 xu (1 lần/lượt).
  Widget _comboChest() {
    return Center(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: _chestOpened ? null : _openChest,
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E1),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: GameColors.accent, width: 2),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ChestWidget(size: 56, openAmount: _chestOpened ? 1 : 0),
              const SizedBox(width: 10),
              Text(
                _chestOpened
                    ? (_chestCoins > 0
                        ? 'Rương mở rồi! +$_chestCoins xu'
                        : 'Rương mở rồi!')
                    : 'Rương bất ngờ! Chạm để mở',
                style: const TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: GameColors.ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _infoBox(String text, Color color) {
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
}
