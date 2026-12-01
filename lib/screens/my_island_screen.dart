// Màn «Đảo của tớ» (F7 mục 7C.3): xây/nâng cấp 5 công trình bằng xu,
// công trình hiện trên đảo nhà, thanh «Đảo đạt N%».

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/effects/coin_fly.dart';
import '../game/island/island_build_logic.dart';
import '../game/island/island_build_painter.dart';
import '../providers/app_providers.dart';
import '../theme/game_theme.dart';

class MyIslandScreen extends ConsumerWidget {
  const MyIslandScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final defs = ref.watch(islandBuildDefsProvider).valueOrNull ?? const [];
    final levels =
        ref.watch(islandBuildLevelsProvider).valueOrNull ?? const {};
    final coins = ref.watch(coinsProvider).valueOrNull ?? 0;
    final percent = islandProgressPercent(defs, levels);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Đảo của tớ',
            style:
                TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w700)),
        backgroundColor: GameColors.seaDeep,
        foregroundColor: Colors.white,
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CoinWidget(size: 22),
                const SizedBox(width: 4),
                Text('$coins',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: IslandProgressBar(percent: percent),
          ),
          SizedBox(
            height: 250,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: CustomPaint(
                painter: IslandHomePainter(levels: levels),
                size: Size.infinite,
              ),
            ),
          ),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(12),
              itemCount: defs.length,
              itemBuilder: (context, i) {
                final b = defs[i];
                final level = levels[b.id] ?? 0;
                return IslandBuildCard(
                  building: b,
                  level: level,
                  coins: coins,
                  onUpgrade: () => _upgrade(context, ref, b, level),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _upgrade(
    BuildContext context,
    WidgetRef ref,
    IslandBuilding building,
    int level,
  ) async {
    final price = nextLevelPrice(building, level);
    if (price == null) return;
    final db = ref.read(databaseProvider);
    final next = await db.upgradeIslandBuilding(building.id, price);
    if (!context.mounted) return;
    if (next == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Chưa đủ xu — luyện thêm để kiếm xu nhé!')),
      );
      return;
    }
    ref.read(soundServiceProvider).playBuy();
    ref.read(progressRefreshProvider.notifier).state++;
    // Huy hiệu «Thợ xây đảo» khi có công trình đầu tiên.
    await checkBadges(ref);
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content: Text(next == 1
              ? 'Đã xây ${building.name}!'
              : '${building.name} lên cấp $next!')),
    );
  }
}

/// Thanh «Đảo đạt N%» (widget thuần để test tràn).
class IslandProgressBar extends StatelessWidget {
  const IslandProgressBar({super.key, required this.percent});

  final int percent;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Đảo đạt $percent%',
          style: const TextStyle(
            fontFamily: 'Baloo2',
            fontWeight: FontWeight.w800,
            fontSize: 20,
            color: GameColors.ink,
          ),
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: LinearProgressIndicator(
            value: percent / 100,
            minHeight: 14,
            backgroundColor: GameColors.fog,
            color: GameColors.correct,
          ),
        ),
      ],
    );
  }
}

/// Thẻ một công trình: tên, mô tả, cấp hiện tại (sao), nút xây/nâng
/// cấp ≥ 56 dp (widget thuần để test tràn).
class IslandBuildCard extends StatelessWidget {
  const IslandBuildCard({
    super.key,
    required this.building,
    required this.level,
    required this.coins,
    required this.onUpgrade,
  });

  final IslandBuilding building;
  final int level;
  final int coins;
  final VoidCallback onUpgrade;

  @override
  Widget build(BuildContext context) {
    final price = nextLevelPrice(building, level);
    final maxed = price == null;
    final afford = !maxed && coins >= price;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      color: GameColors.fog,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    building.name,
                    style: const TextStyle(
                      fontFamily: 'Baloo2',
                      fontWeight: FontWeight.w700,
                      fontSize: 19,
                      color: GameColors.ink,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < building.maxLevel; i++)
                      Icon(
                        i < level ? Icons.star : Icons.star_border,
                        size: 22,
                        color: i < level
                            ? GameColors.accent
                            : GameColors.mystery,
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              building.desc,
              style: const TextStyle(fontFamily: 'Nunito', fontSize: 14),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 56,
              width: double.infinity,
              child: maxed
                  ? const FilledButton(
                      onPressed: null,
                      child: Text('Đã cấp cao nhất!',
                          style: TextStyle(fontSize: 17)),
                    )
                  : FilledButton.icon(
                      onPressed: afford ? onUpgrade : null,
                      style: FilledButton.styleFrom(
                          backgroundColor: GameColors.accent),
                      icon: const CoinWidget(size: 20),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          afford
                              ? (level == 0
                                  ? 'Xây — $price xu'
                                  : 'Nâng cấp ${level + 1} — $price xu')
                              : 'Còn thiếu ${price - coins} xu',
                          style: const TextStyle(fontSize: 17),
                        ),
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
