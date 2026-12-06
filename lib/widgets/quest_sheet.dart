import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/island_catalog.dart';
import '../game/map/island_state.dart';
import '../providers/app_providers.dart';
import '../screens/lesson_screen.dart';
import '../screens/practice_screen.dart';
import '../screens/review_screen.dart';
import '../services/haptic_service.dart';
import '../services/quest_nav_logic.dart';
import '../services/quest_service.dart';
import '../services/scoring.dart';
import '../theme/game_theme.dart';
import '../game/game_image.dart';
import '../game/mascot/mascot_controller.dart';

IconData questIcon(String id) => switch (id) {
      'review_due' => Icons.menu_book,
      'practice_one' => Icons.edit_note,
      'combo3' => Icons.local_fire_department,
      'new_lesson' => Icons.star,
      'weak_skill' => Icons.gps_fixed,
      'answer_any' => Icons.quiz,
      _ => Icons.task_alt,
    };

/// Bảng nhiệm vụ hôm nay (DESIGN F2.3): 3 thẻ 72 dp, chạm thẻ sáng
/// để nhận 10 xu; nhận cả 3 thì rương trượt lên tặng thêm 20 xu.
class QuestSheet extends ConsumerStatefulWidget {
  const QuestSheet({super.key});

  @override
  ConsumerState<QuestSheet> createState() => _QuestSheetState();
}

class _QuestSheetState extends ConsumerState<QuestSheet> {
  bool _showChest = false;
  int _chestStage = 0; // 0 đóng, 1 hé, 2 mở
  Timer? _chestTimer;

  @override
  void dispose() {
    _chestTimer?.cancel();
    super.dispose();
  }

  /// Bấm thẻ nhiệm vụ chưa xong: đưa bé tới đúng chỗ làm nhiệm vụ
  /// (Ôn lại / bài Học / Luyện tập của bài liên quan).
  Future<void> _goToQuest(QuestView q) async {
    final nav = Navigator.of(context);
    final db = ref.read(databaseProvider);
    final profile = await ref.read(activeProfileProvider.future);
    final grade = profile?.grade ?? 5;
    final islands = await ref.read(islandsProvider.future);
    final progress = await ref.read(islandProgressProvider.future);
    if (!mounted) return;

    final order = islandOrderIdsForGrade(grade);
    final bestStars = <String, int>{
      for (final id in order) id: progress[id]?.bestStars ?? 0,
    };
    final parentUnlocked = <String>{
      for (final id in order)
        if (progress[id]?.unlockedByParent ?? false) id,
    };
    final states = <String, IslandDisplayState>{
      for (var i = 0; i < order.length; i++)
        order[i]: islandDisplayState(
          hasData: islands.containsKey(order[i]),
          unlocked: isIslandUnlocked(i, bestStars, parentUnlocked, order),
          bestStars: bestStars[order[i]] ?? 0,
        ),
    };
    final unlockedIds = <String>{
      for (var i = 0; i < order.length; i++)
        if (isIslandUnlocked(i, bestStars, parentUnlocked, order) &&
            islands.containsKey(order[i]))
          order[i],
    };
    final doneByIsland = <String, Set<String>>{};
    final viewedByIsland = <String, Set<String>>{};
    for (final id in unlockedIds) {
      doneByIsland[id] = await db.doneLessonIds(id);
      viewedByIsland[id] = await db.viewedLessonIds(id);
    }
    if (!mounted) return;

    final target = questTargetFor(
      questId: q.id,
      extra: q.extra,
      islandOrder: order,
      islands: islands,
      unlockedIds: unlockedIds,
      doneByIsland: doneByIsland,
      viewedByIsland: viewedByIsland,
      currentIsland: currentIslandId(order, states),
    );
    if (target == null) return;

    nav.pop(); // đóng bảng nhiệm vụ trước khi mở màn hình đích.
    switch (target.kind) {
      case QuestTargetKind.review:
        nav.push(
            MaterialPageRoute(builder: (_) => const ReviewScreen()));
      case QuestTargetKind.lesson:
      case QuestTargetKind.practice:
        final data = islands[target.islandId];
        if (data == null) return;
        final lesson = data.lessonsOnly
            .where((l) => l.lessonId == target.lessonId)
            .firstOrNull;
        if (lesson == null) return;
        final meta =
            islandCatalog.firstWhere((m) => m.id == target.islandId);
        nav.push(MaterialPageRoute(
          builder: (_) => target.kind == QuestTargetKind.lesson
              ? LessonScreen(island: data, lesson: lesson, meta: meta)
              : PracticeScreen(island: data, lesson: lesson, meta: meta),
        ));
    }
  }

  Future<void> _claim(QuestView q) async {
    final quest = ref.read(questServiceProvider);
    final (coins, allDone) = await quest.claim(q.id);
    if (!mounted || coins == 0) return;
    final sound = ref.read(soundServiceProvider);
    sound.playQuestDone();
    ref.read(hapticServiceProvider).fire(HapticEvent.combo);
    // Xong nhiệm vụ ngày: linh vật nhảy múa (F9 mục 3.3).
    fireMascotReaction(ref, MascotState.dance);
    ref.read(progressRefreshProvider.notifier).state++;
    if (allDone) {
      sound.playChest();
      ref.read(hapticServiceProvider).fire(HapticEvent.chest);
      setState(() {
        _showChest = true;
        _chestStage = 0;
      });
      _chestTimer = Timer(const Duration(milliseconds: 350), () {
        if (mounted) setState(() => _chestStage = 1);
        _chestTimer = Timer(const Duration(milliseconds: 300), () {
          if (mounted) setState(() => _chestStage = 2);
        });
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final questsAsync = ref.watch(todayQuestsProvider);
    final streakAsync = ref.watch(streakProvider);
    final streak = streakAsync.valueOrNull;
    return SafeArea(
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: GameColors.mystery,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Nhiệm vụ hôm nay',
                    style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      color: GameColors.ink,
                    ),
                  ),
                ),
                if (streak != null)
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerRight,
                      child: Text(
                        '🔥 ${streak.current} · kỷ lục: ${streak.best}',
                        style: const TextStyle(
                            fontSize: 15, color: GameColors.ink),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_showChest)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  children: [
                    GameImage(
                      assetPath: switch (_chestStage) {
                        0 => 'assets/images/ui/chest_closed.webp',
                        1 => 'assets/images/ui/chest_half.webp',
                        _ => 'assets/images/ui/chest_open.webp',
                      },
                      width: 110,
                      height: 110,
                      fallback: const Icon(Icons.card_giftcard,
                          size: 90, color: GameColors.accent),
                    ),
                    const Text(
                      'Xong cả 3 nhiệm vụ! +20 xu 🎁',
                      style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                        color: GameColors.ink,
                      ),
                    ),
                  ],
                ),
              ),
            questsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const Text('Chưa tải được nhiệm vụ.'),
              data: (quests) => Column(
                children: [
                  for (final q in quests) ...[
                    _QuestCard(
                      quest: q,
                      onClaim: () => _claim(q),
                      onGo: () => _goToQuest(q),
                    ),
                    const SizedBox(height: 10),
                  ],
                ],
              ),
            ),
            const Divider(),
            const Text(
              'Xong cả 3 → thêm 20 xu 🎁',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 15, color: GameColors.ink),
            ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuestCard extends StatefulWidget {
  const _QuestCard({
    required this.quest,
    required this.onClaim,
    required this.onGo,
  });

  final QuestView quest;
  final VoidCallback onClaim;

  /// Bấm thẻ khi nhiệm vụ chưa xong: tới chỗ làm nhiệm vụ.
  final VoidCallback onGo;

  @override
  State<_QuestCard> createState() => _QuestCardState();
}

class _QuestCardState extends State<_QuestCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _glow;

  @override
  void initState() {
    super.initState();
    _glow = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
    if (widget.quest.claimable) _glow.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_QuestCard old) {
    super.didUpdateWidget(old);
    if (widget.quest.claimable && !_glow.isAnimating) {
      _glow.repeat(reverse: true);
    } else if (!widget.quest.claimable && _glow.isAnimating) {
      _glow.stop();
    }
  }

  @override
  void dispose() {
    _glow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = widget.quest;
    final claimable = q.claimable;
    return AnimatedBuilder(
      animation: _glow,
      builder: (context, child) {
        final glow = claimable ? 0.25 + 0.35 * _glow.value : 0.0;
        return Container(
          // Thẻ co giãn theo nội dung: tiêu đề dài 2 dòng vẫn chứa
          // gọn thanh tiến trình trong thẻ (trước đây height: 72 cố
          // định làm thanh tràn đè viền dưới).
          constraints: const BoxConstraints(minHeight: 72),
          decoration: BoxDecoration(
            color: q.claimed
                ? GameColors.fog.withOpacity(0.6)
                : GameColors.fog,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: claimable ? GameColors.accent : GameColors.mystery,
              width: claimable ? 3 : 1.5,
            ),
            boxShadow: claimable
                ? [
                    BoxShadow(
                      color: GameColors.accent.withOpacity(glow),
                      blurRadius: 14,
                      spreadRadius: 2,
                    )
                  ]
                : null,
          ),
          child: child,
        );
      },
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        // Đã xong chờ nhận → nhận xu; chưa xong → tới chỗ làm
        // nhiệm vụ; đã nhận rồi → không bấm được nữa.
        onTap: claimable
            ? widget.onClaim
            : (q.done ? null : widget.onGo),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Icon(questIcon(q.id),
                  size: 30,
                  color: q.claimed
                      ? GameColors.mystery
                      : GameColors.seaDeep),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      q.title,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: q.claimed
                            ? GameColors.mystery
                            : GameColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Expanded(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(5),
                            child: LinearProgressIndicator(
                              value: q.target == 0
                                  ? 0
                                  : q.progress / q.target,
                              minHeight: 10,
                              backgroundColor:
                                  GameColors.seaLight.withOpacity(0.3),
                              color: GameColors.seaDeep,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text('${q.progress}/${q.target}',
                            style: const TextStyle(
                                fontSize: 13, color: GameColors.ink)),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (q.claimed)
                const Icon(Icons.check_circle,
                    color: GameColors.correct, size: 28)
              else
                Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '+10 xu',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: claimable
                            ? GameColors.accent
                            : GameColors.mystery,
                      ),
                    ),
                    if (claimable)
                      const Text(
                        'Chạm để nhận!',
                        style: TextStyle(
                            fontSize: 12, color: GameColors.accent),
                      ),
                  ],
                ),
              if (!q.done)
                const Icon(Icons.chevron_right,
                    color: GameColors.seaDeep, size: 26),
            ],
          ),
        ),
      ),
    );
  }
}
