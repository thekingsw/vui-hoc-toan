import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/game_theme.dart';
import '../game_image.dart';
import 'boss_logic.dart';

/// Trạng thái kết thúc lượt Thử thách cho BossArena (F5).
enum BossFinish { none, defeated, escaped }

/// Sân boss ở đầu màn Thử thách (F5 — SPEC + DESIGN mục F5):
/// boss nhấp nhô, trúng đòn nháy trắng + shake + «-1» bay lên,
/// thanh máu 10 khúc với vạch sao ở mốc 6/8/9 trúng và 3 rương
/// thưởng phía trên thanh máu ở các mốc còn nửa máu / còn 3/10 /
/// hạ gục (xu boss tính theo máu đã đánh — xem boss_logic).
/// Màn cha truyền [hits] (số câu đúng), [combo], [lastCorrect] và
/// [answerSeq] (tăng sau mỗi câu trả lời) để chạy hoạt hình;
/// [finished] để chạy cảnh gục / chạy thoát cuối lượt.
/// [mini] = dạng thu gọn 56 dp khi bàn phím mở.
class BossArena extends StatefulWidget {
  const BossArena({
    super.key,
    required this.hits,
    required this.total,
    required this.bossId,
    required this.bossName,
    this.hue = 0,
    this.reduceEffects = false,
    this.combo = 0,
    this.lastCorrect,
    this.answerSeq = 0,
    this.finished = BossFinish.none,
    this.mini = false,
  });

  final int hits;
  final int total;

  /// Id sprite: 'crab' | 'octopus' | 'ghostship' (rỗng = vẽ dự phòng).
  final String bossId;
  final String bossName;

  /// Góc xoay màu theo đảo (độ) — DESIGN F5.5.
  final double hue;
  final bool reduceEffects;
  final int combo;
  final bool? lastCorrect;
  final int answerSeq;
  final BossFinish finished;
  final bool mini;

  @override
  State<BossArena> createState() => _BossArenaState();
}

class _BossArenaState extends State<BossArena>
    with TickerProviderStateMixin {
  late final AnimationController _bobCtrl;
  late final AnimationController _hitCtrl;
  late final AnimationController _laughCtrl;
  late final AnimationController _dizzyCtrl;
  late final AnimationController _defeatCtrl;
  late final AnimationController _escapeCtrl;
  late final AnimationController _barCtrl;
  // Rung nhẹ 1 lần khi boss chuyển sang pha 2 (máu còn ≤ nửa).
  late final AnimationController _phaseCtrl;

  double _barFrom = 0;
  double _barTo = 0;

  bool get _phase2 =>
      widget.finished == BossFinish.none &&
      isPhase2(widget.hits, widget.total);

  @override
  void initState() {
    super.initState();
    _bobCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1800));
    if (!widget.reduceEffects) _bobCtrl.repeat(reverse: true);
    _hitCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _laughCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    _dizzyCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1200));
    _defeatCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 1100));
    _escapeCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 600));
    _barCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 300))
      ..value = 1;
    _phaseCtrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 400));
    _barFrom = widget.hits.toDouble();
    _barTo = widget.hits.toDouble();
  }

  @override
  void didUpdateWidget(BossArena old) {
    super.didUpdateWidget(old);
    if (widget.reduceEffects != old.reduceEffects) {
      if (widget.reduceEffects) {
        _bobCtrl.stop();
      } else if (widget.finished == BossFinish.none) {
        _bobCtrl.repeat(reverse: true);
      }
    }
    if (widget.hits > old.hits) {
      // Trúng đòn: nháy + shake + «-1»; thanh máu chạy 300 ms.
      if (!widget.reduceEffects) {
        _hitCtrl.forward(from: 0);
        if (widget.combo >= 3) _dizzyCtrl.forward(from: 0);
      }
      _barFrom = old.hits.toDouble();
      _barTo = widget.hits.toDouble();
      _barCtrl.forward(from: 0);
      // Vừa bước sang pha 2: rung nhẹ 1 lần.
      if (!widget.reduceEffects &&
          !isPhase2(old.hits, old.total) &&
          isPhase2(widget.hits, widget.total)) {
        _phaseCtrl.forward(from: 0);
      }
    }
    if (widget.answerSeq > old.answerSeq && widget.lastCorrect == false) {
      // Sai: boss lắc người cười (DESIGN F5.3).
      if (!widget.reduceEffects) _laughCtrl.forward(from: 0);
    }
    if (widget.finished != old.finished) {
      _bobCtrl.stop();
      if (widget.finished == BossFinish.defeated) {
        _defeatCtrl.forward(from: 0);
      } else if (widget.finished == BossFinish.escaped) {
        _escapeCtrl.forward(from: 0);
      }
    }
  }

  @override
  void dispose() {
    _bobCtrl.dispose();
    _hitCtrl.dispose();
    _laughCtrl.dispose();
    _dizzyCtrl.dispose();
    _defeatCtrl.dispose();
    _escapeCtrl.dispose();
    _barCtrl.dispose();
    _phaseCtrl.dispose();
    super.dispose();
  }

  double get _displayHits =>
      _barFrom + (_barTo - _barFrom) * Curves.easeOutCubic.transform(_barCtrl.value);

  @override
  Widget build(BuildContext context) {
    if (widget.mini) return _buildMini(context);
    final screenH = MediaQuery.of(context).size.height;
    // Chiều cao sân gồm hàng rương mốc máu phía trên thanh máu.
    final arenaH = (screenH * 0.26).clamp(148.0, 196.0);
    final bossSize = math.min(112.0, arenaH - 96);
    return Container(
      height: arenaH,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [GameColors.seaLight, GameColors.seaDeep],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        widget.bossName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: 'Baloo2',
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                          shadows: [
                            Shadow(
                                color: Colors.black38,
                                offset: Offset(0, 1),
                                blurRadius: 2),
                          ],
                        ),
                      ),
                    ),
                    Text(
                      '${widget.hits}/${widget.total}',
                      style: const TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                              color: Colors.black38,
                              offset: Offset(0, 1),
                              blurRadius: 2),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(child: Center(child: _bossFigure(bossSize))),
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
                child: _hpBar(),
              ),
            ],
          ),
          if (_phase2)
            const Positioned(
              left: 12,
              right: 12,
              bottom: 72,
              child: Text(
                'Boss nổi giận!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  color: GameColors.sand,
                  shadows: [
                    Shadow(
                        color: Colors.black45,
                        offset: Offset(0, 1),
                        blurRadius: 3),
                  ],
                ),
              ),
            ),
          if (widget.finished == BossFinish.escaped)
            Positioned(
              left: 12,
              right: 12,
              bottom: 72,
              child: Text(
                '${widget.bossName} chạy mất rồi! Mình luyện thêm rồi bắt nó nhé!',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                        color: Colors.black45,
                        offset: Offset(0, 1),
                        blurRadius: 3),
                  ],
                ),
              ),
            ),
          if (widget.finished == BossFinish.defeated &&
              bossPraiseFor(widget.hits) != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: 72,
              child: Text(
                bossPraiseFor(widget.hits)!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                  shadows: [
                    Shadow(
                        color: Colors.black45,
                        offset: Offset(0, 1),
                        blurRadius: 3),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMini(BuildContext context) {
    return Container(
      height: 56,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [GameColors.seaLight, GameColors.seaDeep],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: Row(
        children: [
          SizedBox(width: 32, height: 32, child: _bossSprite(32)),
          const SizedBox(width: 10),
          Expanded(child: _hpBar(mini: true)),
          const SizedBox(width: 10),
          Text(
            '${widget.hits}/${widget.total}',
            style: const TextStyle(
              fontFamily: 'Baloo2',
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }

  /// Thanh máu: [total] khúc bo 6 dp cao 14 dp màu accent; khúc đã
  /// trúng là khoảng rỗng viền mờ. Phía trên thanh máu là hàng rương
  /// mốc máu (dạng đầy đủ), dưới mốc sao có icon sao 16 dp.
  Widget _hpBar({bool mini = false}) {
    final total = widget.total <= 0 ? 1 : widget.total;
    final markers = starMarkers(widget.total);
    return AnimatedBuilder(
      animation: Listenable.merge([_barCtrl, _hitCtrl]),
      builder: (context, _) {
        final shown = _displayHits;
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!mini) _chestRow(total),
            Row(
              children: [
                for (var i = 0; i < total; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(child: _segment(i, shown)),
                ],
              ],
            ),
            if (!mini)
              Row(
                children: [
                  for (var i = 0; i < total; i++) ...[
                    if (i > 0) const SizedBox(width: 3),
                    Expanded(
                      child: SizedBox(
                        height: 16,
                        child: markers.contains(i + 1)
                            ? Center(child: _starMark(i + 1))
                            : null,
                      ),
                    ),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }

  /// Hàng rương thưởng phía trên thanh máu, căn theo đúng lưới khúc
  /// máu (Expanded + khe 3 dp) để rương luôn đứng trên khúc của mốc:
  /// còn nửa máu, còn 3/10, hạ gục. Chưa đạt: rương đóng mờ; đạt:
  /// rương mở sáng. Dạng mini (bàn phím mở) không hiện hàng này.
  Widget _chestRow(int total) {
    final marks = bossRewardRemainingMarks(widget.total);
    final reached = bossRewardReached(widget.hits, widget.total);
    final chestAt = <int, bool>{};
    for (var i = 0; i < marks.length; i++) {
      chestAt[bossChestSegmentIndex(marks[i], total)] = reached[i];
    }
    return Row(
      children: [
        for (var i = 0; i < total; i++) ...[
          if (i > 0) const SizedBox(width: 3),
          Expanded(
            child: SizedBox(
              height: 30,
              child: chestAt.containsKey(i)
                  ? Center(child: _chestMark(i, chestAt[i]!))
                  : null,
            ),
          ),
        ],
      ],
    );
  }

  Widget _chestMark(int segmentIndex, bool reached) {
    return AnimatedScale(
      // Nảy 120 ms khi vừa đạt mốc (đổi key theo trạng thái đạt);
      // giảm hiệu ứng thì đổi trạng thái tức thì, không nảy.
      key: ValueKey('boss-chest-$segmentIndex-$reached'),
      scale: reached ? 1.0 : 0.85,
      duration: widget.reduceEffects
          ? Duration.zero
          : const Duration(milliseconds: 120),
      curve: Curves.easeOutBack,
      child: Opacity(
        opacity: reached ? 1.0 : 0.55,
        child: GameImage(
          assetPath: reached
              ? 'assets/images/ui/chest_open.webp'
              : 'assets/images/ui/chest_closed.webp',
          width: 27,
          height: 27,
          fallback: Icon(
            reached ? Icons.card_giftcard : Icons.card_giftcard_outlined,
            size: 24,
            color: GameColors.sand,
          ),
        ),
      ),
    );
  }

  Widget _segment(int index, double shownHits) {
    // Máu còn lại dồn về trái, khúc đã trúng rỗng dần từ phải sang
    // (hình vẽ DESIGN F5.2). Khúc còn máu khi index < số khúc còn.
    final total = widget.total <= 0 ? 1 : widget.total;
    final leftShown = total - shownHits;
    final lost = index >= leftShown.ceil() ||
        (index == leftShown.floor() && leftShown % 1 < 0.5 && shownHits % 1 > 0);
    // Khúc vừa mất nổ: co lại trong 200 ms đầu của hoạt hình trúng đòn.
    final justLost = index == total - widget.hits &&
        _hitCtrl.isAnimating &&
        _hitCtrl.value < 1 / 3 &&
        !widget.reduceEffects;
    if (justLost) {
      final scale = 1 - (_hitCtrl.value * 3).clamp(0.0, 1.0);
      return Transform.scale(
        scale: scale,
        child: Container(
          height: 14,
          decoration: BoxDecoration(
            color: GameColors.accent,
            borderRadius: BorderRadius.circular(6),
          ),
        ),
      );
    }
    return Container(
      height: 14,
      decoration: BoxDecoration(
        color: lost ? Colors.white.withOpacity(0.15) : GameColors.accent,
        borderRadius: BorderRadius.circular(6),
        border: lost
            ? Border.all(color: Colors.white.withOpacity(0.45), width: 1)
            : null,
      ),
    );
  }

  Widget _starMark(int marker) {
    final reached = widget.hits >= marker;
    return AnimatedScale(
      // Nảy 120 ms khi vừa đạt mốc (đổi key theo trạng thái đạt).
      key: ValueKey('star-$marker-$reached'),
      scale: reached ? 1.0 : 0.8,
      duration: const Duration(milliseconds: 120),
      curve: Curves.easeOutBack,
      child: Icon(
        reached ? Icons.star : Icons.star_border,
        size: 16,
        color: reached ? GameColors.accent : Colors.white70,
      ),
    );
  }

  /// Hình boss kèm mọi hoạt hình (nhấp nhô, trúng đòn, cười, choáng,
  /// khuỵu, gục, chạy thoát).
  Widget _bossFigure(double size) {
    final markers = starMarkers(widget.total);
    final kneel = markers.isNotEmpty && widget.hits >= markers.first;
    return AnimatedBuilder(
      animation: Listenable.merge([
        _bobCtrl,
        _hitCtrl,
        _laughCtrl,
        _dizzyCtrl,
        _defeatCtrl,
        _escapeCtrl,
        _phaseCtrl
      ]),
      builder: (context, child) {
        var dx = 0.0;
        var dy = 0.0;
        var scale = 1.0;
        var rotation = 0.0;
        var opacity = 1.0;
        final reduce = widget.reduceEffects;

        if (!reduce && widget.finished == BossFinish.none) {
          // Nhấp nhô ±5 dp chu kỳ 1,8 s.
          dy += -5 + 10 * Curves.easeInOut.transform(_bobCtrl.value);
        }
        if (kneel) dy += 12; // Khuỵu khi đạt mốc sao 1.
        if (!reduce && _hitCtrl.isAnimating) {
          final t = _hitCtrl.value;
          // Giật lùi 10 dp ×3 trong 250 ms đầu (shake).
          if (t < 250 / 600) {
            final st = t / (250 / 600);
            dx += math.sin(st * math.pi * 3) * 10 * (1 - st);
          }
        }
        if (!reduce && _laughCtrl.isAnimating) {
          // Lắc người cười: scale 1 → 1,06 → 1 trong 400 ms.
          scale *= 1 + 0.06 * math.sin(_laughCtrl.value * math.pi);
        }
        if (!reduce && _phaseCtrl.isAnimating) {
          // Rung nhẹ 1 lần khi chuyển pha 2 (400 ms).
          final t = _phaseCtrl.value;
          dx += math.sin(t * math.pi * 4) * 6 * (1 - t);
          scale *= 1 + 0.04 * math.sin(t * math.pi);
        }
        if (widget.finished == BossFinish.defeated) {
          final t = _defeatCtrl.value;
          if (reduce) {
            opacity = (1 - t).clamp(0.0, 1.0);
          } else if (t > 150 / 1100) {
            // Sau khựng 150 ms: xoay 2 vòng, thu nhỏ về 0 (700 ms).
            final gt = ((t - 150 / 1100) / (700 / 1100)).clamp(0.0, 1.0);
            final eased = Curves.easeInBack.transform(gt);
            rotation = eased * math.pi * 4;
            scale *= (1 - eased).clamp(0.0, 1.0);
          }
        }
        if (widget.finished == BossFinish.escaped) {
          final t = _escapeCtrl.value;
          if (reduce) {
            opacity = (1 - t).clamp(0.0, 1.0);
          } else {
            // Lướt ra phải trong 600 ms.
            dx += Curves.easeIn.transform(t) * (size * 2.2);
            rotation = t * 0.25;
          }
        }

        return SizedBox(
          width: size * 1.6,
          height: size,
          child: Stack(
            alignment: Alignment.center,
            clipBehavior: Clip.none,
            children: [
              if (!reduce &&
                  widget.finished == BossFinish.defeated &&
                  _defeatCtrl.value > 850 / 1100)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _SmokePainter(
                        ((_defeatCtrl.value - 850 / 1100) / (250 / 1100))
                            .clamp(0.0, 1.0)),
                  ),
                ),
              Transform.translate(
                offset: Offset(dx, dy),
                child: Transform.rotate(
                  angle: rotation,
                  child: Transform.scale(
                    scale: scale,
                    child: Opacity(opacity: opacity, child: child),
                  ),
                ),
              ),
              if (!reduce && _hitCtrl.isAnimating) ...[
                // Chữ «-1» bay lên 30 dp mờ dần 600 ms.
                Positioned(
                  top: -6 - 30 * _hitCtrl.value,
                  child: Opacity(
                    opacity: (1 - _hitCtrl.value).clamp(0.0, 1.0),
                    child: const Text(
                      '-1',
                      style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                              color: Colors.black45,
                              offset: Offset(0, 1),
                              blurRadius: 3),
                        ],
                      ),
                    ),
                  ),
                ),
                // 6 chấm vụn bắn ra quanh boss.
                Positioned.fill(
                  child: CustomPaint(
                    painter: _BurstPainter(_hitCtrl.value),
                  ),
                ),
              ],
              if (!reduce && _dizzyCtrl.isAnimating)
                ..._dizzyStars(size),
            ],
          ),
        );
      },
      child: _bossSprite(size),
    );
  }

  /// 3 ngôi sao nhỏ xoay quanh đầu boss khi choáng (combo ≥ 3, 1,2 s).
  List<Widget> _dizzyStars(double size) {
    final t = _dizzyCtrl.value;
    final stars = <Widget>[];
    for (var i = 0; i < 3; i++) {
      final angle = t * math.pi * 2 + i * math.pi * 2 / 3;
      final r = size * 0.42;
      stars.add(Positioned(
        left: size * 0.8 + math.cos(angle) * r - 8,
        top: size * 0.18 + math.sin(angle) * r * 0.35 - 8,
        child: Opacity(
          opacity: (1 - t * 0.5).clamp(0.0, 1.0),
          child: const Icon(Icons.star, size: 16, color: GameColors.sand),
        ),
      ));
    }
    return stars;
  }

  Widget _bossSprite(double size) {
    Widget sprite;
    if (widget.bossId.isEmpty) {
      sprite = CustomPaint(
        size: Size(size, size),
        painter: _FallbackBossPainter(),
      );
    } else {
      sprite = Image(
        image: gameImageProvider(
            'assets/images/boss/boss_${widget.bossId}.webp'),
        width: size,
        height: size,
        fit: BoxFit.contain,
        errorBuilder: (context, error, stack) => CustomPaint(
          size: Size(size, size),
          painter: _FallbackBossPainter(),
        ),
      );
    }
    // Pha 2: xoay màu thêm 140° cho ngả đỏ/tối hơn.
    final hue = _phase2 ? phase2Hue(widget.hue) : widget.hue;
    if (hue % 360 != 0) {
      sprite = ColorFiltered(
        colorFilter: ColorFilter.matrix(hueMatrix(hue)),
        child: sprite,
      );
    }
    // Nháy trắng 120 ms khi trúng đòn.
    if (!widget.reduceEffects &&
        _hitCtrl.isAnimating &&
        _hitCtrl.value < 120 / 600) {
      sprite = ColorFiltered(
        colorFilter:
            const ColorFilter.mode(Colors.white, BlendMode.srcATop),
        child: sprite,
      );
    }
    return sprite;
  }
}

/// 6 chấm vụn bắn ra quanh boss khi trúng đòn.
class _BurstPainter extends CustomPainter {
  _BurstPainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()..color = GameColors.sand;
    for (var i = 0; i < 6; i++) {
      final angle = i * math.pi / 3 + 0.4;
      final r = 12 + progress * size.width * 0.32;
      final p = center + Offset(math.cos(angle) * r, math.sin(angle) * r * 0.7);
      paint.color = GameColors.sand.withOpacity((1 - progress).clamp(0.0, 1.0));
      canvas.drawCircle(p, 4 * (1 - progress * 0.5), paint);
    }
  }

  @override
  bool shouldRepaint(_BurstPainter old) => old.progress != progress;
}

/// «Phụt» khói trắng 6 hạt khi boss gục.
class _SmokePainter extends CustomPainter {
  _SmokePainter(this.progress);
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    for (var i = 0; i < 6; i++) {
      final angle = i * math.pi / 3;
      final r = progress * size.width * 0.3;
      final p = center + Offset(math.cos(angle) * r, math.sin(angle) * r * 0.6);
      final paint = Paint()
        ..color = Colors.white.withOpacity(0.55 * (1 - progress));
      canvas.drawCircle(p, 6 + progress * 14, paint);
    }
  }

  @override
  bool shouldRepaint(_SmokePainter old) => old.progress != progress;
}

/// Quái dự phòng vẽ bằng code khi thiếu sprite: thân tròn, mắt to,
/// miệng cười — mặt buồn cười, không đáng sợ (DESIGN F5.5).
class _FallbackBossPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final body = Paint()..color = GameColors.accent;
    final outline = Paint()
      ..color = GameColors.ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = w * 0.03;
    final bodyRect = Rect.fromLTWH(w * 0.12, h * 0.22, w * 0.76, h * 0.66);
    canvas.drawOval(bodyRect, body);
    canvas.drawOval(bodyRect, outline);
    // Hai càng nhỏ hai bên.
    for (final cx in [w * 0.10, w * 0.90]) {
      final claw = Rect.fromCircle(center: Offset(cx, h * 0.42), radius: w * 0.10);
      canvas.drawOval(claw, body);
      canvas.drawOval(claw, outline);
    }
    // Mắt to.
    final eyeWhite = Paint()..color = Colors.white;
    final pupil = Paint()..color = GameColors.ink;
    for (final cx in [w * 0.38, w * 0.62]) {
      canvas.drawCircle(Offset(cx, h * 0.46), w * 0.085, eyeWhite);
      canvas.drawCircle(Offset(cx, h * 0.46), w * 0.085, outline);
      canvas.drawCircle(Offset(cx, h * 0.48), w * 0.04, pupil);
    }
    // Miệng cười.
    final mouth = Path()
      ..moveTo(w * 0.40, h * 0.64)
      ..quadraticBezierTo(w * 0.5, h * 0.74, w * 0.60, h * 0.64);
    canvas.drawPath(
        mouth,
        Paint()
          ..color = GameColors.ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = w * 0.025
          ..strokeCap = StrokeCap.round);
  }

  @override
  bool shouldRepaint(_FallbackBossPainter old) => false;
}
