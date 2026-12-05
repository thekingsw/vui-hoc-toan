import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/minigame/cannon_screen.dart';
import '../game/minigame/fishing_screen.dart';
import '../game/minigame/mini_widgets.dart';
import '../game/minigame/noel_logic.dart';
import '../game/minigame/noel_screen.dart';
import '../providers/app_providers.dart';
import '../services/minigame_logic.dart';
import '../services/quest_logic.dart';
import '../theme/game_theme.dart';
import '../widgets/snowfall.dart';

/// Màn «Sân chơi» (F6.2): danh sách 2 mini game + lượt xu còn lại hôm nay.
class PlaygroundScreen extends ConsumerWidget {
  const PlaygroundScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(progressRefreshProvider);
    // Tuyết rơi theo event (phase event), tắt khi giảm hiệu ứng.
    final snowfall =
        !ref.watch(reduceEffectsProvider) &&
            (ref.watch(eventThemeProvider).valueOrNull?.snowfall ?? false);
    return Scaffold(
      backgroundColor: const Color(0xFFB3E5FC),
      appBar: AppBar(
        backgroundColor: GameColors.seaDeep,
        foregroundColor: Colors.white,
        title: const Text(
          'Sân chơi',
          style: TextStyle(
            fontFamily: 'Baloo2',
            fontWeight: FontWeight.w700,
            fontSize: 22,
          ),
        ),
      ),
      body: Stack(
        children: [
          FutureBuilder<_PlaygroundData>(
        future: _load(ref),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snapshot.data!;
          final remaining = miniMaxRewardPerDay - data.claimedToday;
          return SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Align(
                  alignment: Alignment.centerRight,
                  child: Text(
                    remaining > 0
                        ? 'Hôm nay còn $remaining lượt có xu'
                        : 'Hôm nay hết xu rồi, nhưng vẫn chơi được nhé!',
                    style: const TextStyle(
                      fontFamily: 'Nunito',
                      fontWeight: FontWeight.w800,
                      fontSize: 15,
                      color: GameColors.ink,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                MiniGameCard(
                  title: 'Câu cá số',
                  subtitle: 'Chạm cá từ bé đến lớn',
                  recordText: data.fishingBest > 0
                      ? 'Kỷ lục: ${data.fishingBest}/5 vòng'
                      : 'Chưa chơi lần nào',
                  imageAsset: 'assets/images/map/deco_fish.webp',
                  onPlay: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const FishingScreen()),
                  ),
                ),
                const SizedBox(height: 16),
                MiniGameCard(
                  title: 'Đại bác',
                  subtitle: 'Bắn trúng thùng có đáp án đúng',
                  recordText: data.cannonBest > 0
                      ? 'Kỷ lục: ${data.cannonBest}/10'
                      : 'Chưa chơi lần nào',
                  imageAsset: 'assets/images/nodes/node_barrels.webp',
                  onPlay: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const CannonScreen()),
                  ),
                ),
                // Trò mùa vụ: chỉ hiện khi season đang mở (cấu hình
                // tải từ Soạn bài; chưa tải được thì ẩn).
                if (data.seasonOpen) ...[
                  const SizedBox(height: 16),
                  MiniGameCard(
                    title: 'Châu rơi Noel',
                    subtitle: 'Chạm đúng giỏ quà trước khi châu rơi xuống',
                    recordText: data.noelBest > 0
                        ? 'Kỷ lục: ${data.noelBest} câu đúng'
                        : 'Chưa chơi lần nào',
                    imageAsset: 'assets/images/minigame/ornament_red.webp',
                    onPlay: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const NoelScreen()),
                    ),
                  ),
                ],
              ],
            ),
          );
        },
          ),
          if (snowfall) const Positioned.fill(child: Snowfall()),
        ],
      ),
    );
  }

  Future<_PlaygroundData> _load(WidgetRef ref) async {
    final db = ref.read(databaseProvider);
    final stats = await db.minigameStats();
    final claimedToday =
        await db.countRewards(miniDayPrefix(todayString(DateTime.now())));
    SeasonConfig? season;
    final seasonRaw = await db.seasonJson();
    if (seasonRaw != null) {
      try {
        season = parseSeasonConfig(jsonDecode(seasonRaw));
      } catch (_) {
        season = null;
      }
    }
    return _PlaygroundData(
      fishingBest: stats['fishing']?.bestScore ?? 0,
      cannonBest: stats['cannon']?.bestScore ?? 0,
      claimedToday: claimedToday,
      seasonOpen: seasonIsOpen(season, todayString(DateTime.now())),
      noelBest: stats[noelGameId]?.bestScore ?? 0,
    );
  }
}

class _PlaygroundData {
  const _PlaygroundData({
    required this.fishingBest,
    required this.cannonBest,
    required this.claimedToday,
    required this.seasonOpen,
    required this.noelBest,
  });

  final int fishingBest;
  final int cannonBest;
  final int claimedToday;

  /// Season mini game đang mở (hiện thẻ Châu rơi Noel).
  final bool seasonOpen;
  final int noelBest;
}
