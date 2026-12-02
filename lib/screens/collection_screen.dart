import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/island_catalog.dart';
import '../providers/app_providers.dart';
import '../services/badge_logic.dart';
import '../services/badge_service.dart';
import '../services/database_service.dart';
import '../services/quest_logic.dart' show todayString;
import '../theme/game_theme.dart';
import '../widgets/badge_frame.dart';
import '../widgets/mascot.dart';

/// Đọc danh sách huy hiệu chưa xem rồi đánh dấu đã xem hết.
/// Trả về tập id chưa xem (để màn Bộ sưu tập gắn dấu «Mới» trong
/// lần mở này) — đọc TRƯỚC khi đánh dấu để không mất dấu.
Future<Set<String>> loadUnseenAndMarkSeen(AppDatabase db) async {
  final rows = await db.badges();
  final unseen = unseenBadgeIds(rows);
  await db.markBadgesSeen();
  return unseen;
}

/// Màn «Bộ sưu tập» (DESIGN F4.3): 2 tab Kỹ năng / Hành trình.
/// Huy hiệu chưa xem hiện chấm đỏ «Mới»; mở màn xong thì đánh dấu
/// đã xem để chấm đỏ ở menu «Thêm» tắt (giữ dấu «Mới» trong lần mở này).
class CollectionScreen extends ConsumerStatefulWidget {
  const CollectionScreen({super.key});

  @override
  ConsumerState<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends ConsumerState<CollectionScreen> {
  Set<String> _unseenIds = const {};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _markSeen());
  }

  /// Đọc danh sách huy hiệu chưa xem TRƯỚC (để gắn dấu «Mới»),
  /// rồi mới đánh dấu đã xem + làm mới chấm đỏ ở menu «Thêm».
  Future<void> _markSeen() async {
    final db = ref.read(databaseProvider);
    final unseen = await loadUnseenAndMarkSeen(db);
    if (!mounted) return;
    setState(() => _unseenIds = unseen);
    ref.read(progressRefreshProvider.notifier).state++;
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bộ sưu tập',
              style: TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w700)),
          backgroundColor: GameColors.seaDeep,
          foregroundColor: Colors.white,
          bottom: const TabBar(
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: GameColors.accent,
            tabs: [
              Tab(text: 'Kỹ năng'),
              Tab(text: 'Hành trình'),
            ],
          ),
        ),
        body: TabBarView(children: [
          _SkillTab(unseenIds: _unseenIds),
          _JourneyTab(unseenIds: _unseenIds),
        ]),
      ),
    );
  }
}

class _SkillTab extends ConsumerWidget {
  const _SkillTab({required this.unseenIds});

  final Set<String> unseenIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return FutureBuilder(
      future: Future.wait([
        ref.read(badgeServiceProvider).skills(),
        db.skillWindows(),
        db.badges(),
      ]),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final skills = snap.data![0] as Map<String, SkillInfo>;
        final windows = snap.data![1] as Map<String, List<(int, bool)>>;
        final badgeRows = snap.data![2] as List<Map<String, Object?>>;
        final earnedAt = {
          for (final r in badgeRows)
            r['badge_id'] as String: (r['earned_at'] as int?) ?? 0
        };
        final earnedCount = earnedAt.keys
            .where((id) => id.startsWith('skill:'))
            .length;
        final total = skills.length * 3;
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  const MascotWidget(mood: MascotMood.happy, size: 56),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Con đã sưu tầm được $earnedCount / $total huy hiệu kỹ năng!',
                      style: const TextStyle(
                        fontFamily: 'Baloo2',
                        fontWeight: FontWeight.w700,
                        fontSize: 18,
                        color: GameColors.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.all(12),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 3,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.78,
                ),
                itemCount: skills.length,
                itemBuilder: (context, i) {
                  final info = skills.values.elementAt(i);
                  final window = windows[info.id] ?? const <(int, bool)>[];
                  final days = window
                      .map((x) => todayString(
                          DateTime.fromMillisecondsSinceEpoch(x.$1)))
                      .toSet()
                      .length;
                  final tier = evaluateSkillTier(
                      window.map((x) => x.$2).toList(), days);
                  final correct = window.where((x) => x.$2).length;
                  final earned = tier > 0;
                  // Ước lượng số câu còn thiếu cho bậc kế.
                  final need = switch (tier) {
                    0 => 10 - window.length,
                    1 => 20 - window.length,
                    2 => 0,
                    _ => 0,
                  };
                  return GestureDetector(
                    onTap: () => _showDetail(
                      context,
                      info: info,
                      tier: tier,
                      correct: correct,
                      total: window.length,
                      earnedAtMs: earned
                          ? earnedAt['skill:${info.id}:$tier']
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        BadgeFrame(
                          icon: info.icon,
                          tier: tier,
                          earned: earned,
                          size: 76,
                          isNew: earned &&
                              unseenIds.contains('skill:${info.id}:$tier'),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          info.name,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                        Text(
                          earned
                              ? 'Bậc ${['', 'Đồng', 'Bạc', 'Vàng'][tier]}'
                              : (need > 0 ? 'còn ~$need câu' : 'sắp được rồi!'),
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 12,
                            color: GameColors.mystery,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        );
      },
    );
  }

  void _showDetail(
    BuildContext context, {
    required SkillInfo info,
    required int tier,
    required int correct,
    required int total,
    required int? earnedAtMs,
  }) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            BadgeFrame(icon: info.icon, tier: tier, earned: tier > 0, size: 140),
            const SizedBox(height: 12),
            Text(
              info.badgeName,
              style: const TextStyle(
                fontFamily: 'Baloo2',
                fontWeight: FontWeight.w800,
                fontSize: 24,
                color: GameColors.ink,
              ),
            ),
            Text(
              tier > 0
                  ? 'Bậc ${['', 'Đồng', 'Bạc', 'Vàng'][tier]} · ${info.name}'
                  : info.name,
              style: const TextStyle(
                  fontFamily: 'Nunito', color: GameColors.mystery),
            ),
            const SizedBox(height: 8),
            Text(
              total == 0
                  ? 'Con chưa làm câu nào của kỹ năng này.'
                  : 'Con đúng $correct/$total câu gần nhất.',
              style: const TextStyle(fontFamily: 'Nunito', fontSize: 16),
            ),
            if (earnedAtMs != null)
              Text(
                'Nhận ngày ${_fmt(earnedAtMs)}',
                style: const TextStyle(
                    fontFamily: 'Nunito', color: GameColors.mystery),
              ),
          ],
        ),
      ),
    );
  }

  String _fmt(int ms) {
    final d = DateTime.fromMillisecondsSinceEpoch(ms);
    return '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}

class _JourneyTab extends ConsumerWidget {
  const _JourneyTab({required this.unseenIds});

  final Set<String> unseenIds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    // Huy hiệu sao từng đảo theo lớp của hồ sơ đang chọn (Đợt 4).
    final grade = ref.watch(activeProfileProvider).valueOrNull?.grade ?? 5;
    return FutureBuilder(
      future: Future.wait([
        ref.read(badgeServiceProvider).journeyDefs(),
        db.earnedBadgeIds(),
        db.allIslandProgress(),
      ]),
      builder: (context, snap) {
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        final journey = snap.data![0] as Map<String, dynamic>;
        final earned = snap.data![1] as Set<String>;
        final progress = snap.data![2] as Map<String, IslandProgress>;
        final cells = <Widget>[];
        for (final key in ['comeback', 'graduated', 'streak']) {
          final def = Map<String, dynamic>.from(journey[key] as Map? ?? {});
          final milestones =
              (def['milestones'] as List? ?? []).map((e) => (e as num).toInt());
          for (final m in milestones) {
            final got = earned.contains('$key:$m');
            cells.add(_cell(
              icon: def['icon'] as String? ?? 'star',
              earned: got,
              isNew: unseenIds.contains('$key:$m'),
              label: '${def['name'] ?? key} $m',
              sub: def['desc'] as String? ?? '',
            ));
          }
        }
        final starsDef =
            Map<String, dynamic>.from(journey['stars'] as Map? ?? {});
        for (final meta in catalogForGrade(grade)) {
          final p = progress[meta.id];
          final got = earned.contains('stars:${meta.id}') ||
              (p != null && p.bestStars >= 3);
          cells.add(_cell(
            icon: starsDef['icon'] as String? ?? 'star',
            earned: got,
            isNew: unseenIds.contains('stars:${meta.id}'),
            label: '${starsDef['name'] ?? 'Sao biển'} · ${meta.title}',
            sub: starsDef['desc'] as String? ?? '',
          ));
        }
        // F7 mục 7C: huy hiệu một mốc «Người tiết kiệm» + «Thợ xây đảo».
        for (final key in ['saver', 'builder']) {
          final def = Map<String, dynamic>.from(journey[key] as Map? ?? {});
          cells.add(_cell(
            icon: def['icon'] as String? ?? 'star',
            earned: earned.contains('$key:1'),
            isNew: unseenIds.contains('$key:1'),
            label: '${def['name'] ?? key}',
            sub: def['desc'] as String? ?? '',
          ));
        }
        return GridView.count(
          crossAxisCount: 3,
          crossAxisSpacing: 12,
          mainAxisSpacing: 12,
          childAspectRatio: 0.78,
          padding: const EdgeInsets.all(12),
          children: cells,
        );
      },
    );
  }

  Widget _cell({
    required String icon,
    required bool earned,
    required String label,
    required String sub,
    bool isNew = false,
  }) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        BadgeFrame(icon: icon, tier: 0, earned: earned, size: 76, isNew: isNew),
        const SizedBox(height: 6),
        Text(
          label,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Nunito',
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        Text(
          earned ? 'Đã nhận!' : sub,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontFamily: 'Nunito',
            fontSize: 11,
            color: GameColors.mystery,
          ),
        ),
      ],
    );
  }
}
