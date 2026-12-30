import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/treasure_logic.dart';
import '../providers/app_providers.dart';
import '../services/treasure_schedule.dart';
import 'treasure_exam_screen.dart';

/// Màn Đảo Kho Báu riêng (anh chốt hướng 26/12/2026): vào được
/// từ khi bắt đầu đếm ngược 7 ngày cuối tháng, đếm ngược kết
/// thúc (ngày thi) thuyền mới bấm vào thi được. Vào đảo có lớp
/// sương mù tan dần. Phần đề thi nối sau khi soạn xong bài
/// luyện tập (anh dặn để đề thi lại).
class TreasureIslandScreen extends ConsumerStatefulWidget {
  const TreasureIslandScreen({super.key, this.fetchSchedule = true});

  /// false khi chụp golden/test: dùng lịch mặc định, không gọi mạng.
  final bool fetchSchedule;

  @override
  ConsumerState<TreasureIslandScreen> createState() =>
      _TreasureIslandScreenState();
}

class _TreasureIslandScreenState extends ConsumerState<TreasureIslandScreen>
    with TickerProviderStateMixin {
  late final AnimationController _fog;
  late final AnimationController _sail;
  TreasureSchedule _schedule = TreasureSchedule.fallback();

  @override
  void initState() {
    super.initState();
    _fog = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1600),
    )..forward();
    _sail = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat(reverse: true);
    // Lịch đợt thi anh đặt trên Soạn bài; chưa có thì cuối tháng.
    if (widget.fetchSchedule) fetchTreasureSchedule().then((s) {
      if (mounted) setState(() => _schedule = s);
    });
  }

  void _enterExam() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TreasureExamScreen(schedule: _schedule),
      ),
    );
  }

  @override
  void dispose() {
    _fog.dispose();
    _sail.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final days = _schedule.daysUntil(now);
    final isExamDay = days <= 0;
    final width = MediaQuery.of(context).size.width;
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: Image.asset(
              'assets/images/treasure_map_bg.webp',
              fit: BoxFit.cover,
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: Row(
                    children: [
                      _PillButton(
                        icon: Icons.arrow_back,
                        label: 'Bản đồ',
                        onTap: () => Navigator.of(context).pop(),
                      ),
                      const Spacer(),
                      _PillButton(
                        icon: Icons.emoji_events_outlined,
                        label: 'Tủ kho báu',
                        onTap: () => _openTreasureCabinet(context, ref, _schedule),
                      ),
                      const SizedBox(width: 8),
                      _PillButton(
                        icon: Icons.timer_outlined,
                        label: isExamDay ? 'Hôm nay thi!' : 'Còn $days ngày',
                        onTap: null,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'ĐẢO KHO BÁU',
                  style: TextStyle(
                    fontFamily: 'Baloo2',
                    fontSize: 34,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFFFFC94D),
                    shadows: [
                      Shadow(color: Color(0xFF6B3A00), offset: Offset(0, 3)),
                    ],
                  ),
                ),
                // Mẫu xanh ngọc ban ngày anh chọn 27/12: đảo và
                // thuyền cáo nằm sẵn trong ảnh nền, không ghép
                // thêm lớp đảo/thuyền. Bấm vào thuyền (góc dưới
                // phải) là vào thi khi tới ngày.
                Expanded(
                  child: Stack(
                    children: [
                      Positioned(
                        right: 0,
                        bottom: 0,
                        width: width * 0.45,
                        height: 220,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () {
                            if (isExamDay) {
                              _enterExam();
                            } else {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                      'Thuyền đang chờ ngày thi, còn $days ngày nữa nhé!'),
                                ),
                              );
                            }
                          },
                        ),
                      ),
                      if (isExamDay)
                        Positioned(
                          bottom: 24,
                          left: 0,
                          right: 0,
                          child: Center(
                            child: AnimatedBuilder(
                              animation: _sail,
                              builder: (context, child) {
                                final dy =
                                    math.sin(_sail.value * math.pi * 4) * 4;
                                return Transform.translate(
                                  offset: Offset(0, dy),
                                  child: child,
                                );
                              },
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 20, vertical: 8),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFB07A2A),
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                      color: const Color(0xFFFFE9A8), width: 2),
                                ),
                                child: GestureDetector(
                                  onTap: _enterExam,
                                  child: const Text(
                                  'Vào thi',
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      // Nút thi TEST câu giả chỉ khi Soạn bài bật
                      // chế độ TEST; thi thật không hiện nút giả.
                      if (_schedule.testMode)
                        Positioned(
                        bottom: 76,
                        left: 0,
                        right: 0,
                        child: Center(
                          child: Material(
                            color: const Color(0xFFFFF3CD).withOpacity(0.95),
                            borderRadius: BorderRadius.circular(18),
                            child: InkWell(
                              onTap: _enterExam,
                              borderRadius: BorderRadius.circular(18),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 18, vertical: 10),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(18),
                                  border: Border.all(
                                      color: const Color(0xFFFFC94D),
                                      width: 2),
                                ),
                                child: const Text(
                                  '🧪 Thi TEST 15 câu giả',
                                  style: TextStyle(
                                    fontFamily: 'Nunito',
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF6B3A00),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Sao vàng và xu lấp lánh bay quanh đảo (animation
          // sống, đảo kho báu khác đảo học thường).
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _sail,
                builder: (context, _) => CustomPaint(
                  painter: _SparklePainter(t: _sail.value),
                ),
              ),
            ),
          ),
          // Lớp sương mù khi vào đảo: phủ trắng mờ rồi tan dần.
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _fog,
                builder: (context, _) {
                  final opacity =
                      (1 - Curves.easeOut.transform(_fog.value)) * 0.92;
                  if (opacity <= 0.01) return const SizedBox.shrink();
                  return DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.white.withOpacity(opacity),
                          const Color(0xFFE8E4F5).withOpacity(opacity),
                          Colors.white.withOpacity(opacity * 0.85),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PillButton extends StatelessWidget {
  const _PillButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF065F5B).withOpacity(0.88),
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: const Color(0xFFFFC94D), width: 1.5),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18, color: const Color(0xFFFFE9A8)),
              const SizedBox(width: 6),
              Text(
                label,
                style: const TextStyle(
                  fontFamily: 'Nunito',
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFFE9A8),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}


void _openTreasureCabinet(
    BuildContext context, WidgetRef ref, TreasureSchedule schedule) {
  showModalBottomSheet<void>(
    context: context,
    backgroundColor: const Color(0xFFFFF6E0),
    isScrollControlled: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (context) => _TreasureShopSheet(schedule: schedule),
  );
}

/// Cửa hàng Đảo Kho Báu thật: số dư kim cương, mua bằng kim
/// cương, vật phẩm đã có đánh dấu. Bộ limited theo tháng của
/// đợt thi, qua tháng hết bán (đổi mã theo tháng).
class _TreasureShopSheet extends ConsumerStatefulWidget {
  const _TreasureShopSheet({required this.schedule});

  final TreasureSchedule schedule;

  @override
  ConsumerState<_TreasureShopSheet> createState() =>
      _TreasureShopSheetState();
}

class _TreasureShopSheetState extends ConsumerState<_TreasureShopSheet> {
  int _diamonds = 0;
  Set<String> _owned = {};
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _reload();
  }

  Future<void> _reload() async {
    final db = ref.read(databaseProvider);
    final diamonds = await db.treasureDiamonds();
    final owned = await db.treasureOwnedItems();
    if (!mounted) return;
    setState(() {
      _diamonds = diamonds;
      _owned = owned;
      _loading = false;
    });
  }

  Future<void> _buy(TreasureShopItem item) async {
    final ok =
        await ref.read(databaseProvider).buyTreasureItem(item.id, item.diamonds);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(ok
            ? 'Đã đổi ${item.name}!'
            : 'Chưa đủ kim cương, thi đợt sau tích tiếp nhé con!')));
    if (ok) await _reload();
  }

  @override
  Widget build(BuildContext context) {
    final items = treasureShopItems(widget.schedule.eventDate);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Cửa hàng Đảo Kho Báu',
              style: TextStyle(
                fontFamily: 'Baloo2',
                fontSize: 22,
                fontWeight: FontWeight.bold,
                color: Color(0xFF6B3A00),
              ),
            ),
            const SizedBox(height: 4),
            Text(
              _loading
                  ? 'Đang đếm kim cương…'
                  : '💎 Kim cương của con: $_diamonds viên. '
                      'Vật phẩm ở đây chỉ bán bằng kim cương, '
                      'cửa hàng thường không có!',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 14,
                fontWeight: FontWeight.bold,
                color: Color(0xFF7A5A28),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final item in items)
                  _CabinetItem(
                    asset: item.asset,
                    label: '${item.name}\n💎${item.diamonds}',
                    owned: _owned.contains(item.id),
                    canBuy: !_owned.contains(item.id) &&
                        _diamonds >= item.diamonds,
                    onBuy: () => _buy(item),
                  ),
              ],
            ),
            if (_owned.any((id) => !items.any((i) => i.id == id))) ...[
              const SizedBox(height: 14),
              const Text(
                'Bộ sưu tầm của con',
                style: TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF065F5B),
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final id in _owned.where(
                      (id) => !items.any((i) => i.id == id)))
                    Chip(
                      avatar: const Icon(Icons.emoji_events, size: 18),
                      label: Text(id.startsWith('kb-2')
                          ? 'Bộ limited $id'
                          : treasureMilestoneName(id)),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            const Text(
              'Mỗi đợt thi đạt mốc được kim cương, tích lũy không mất. '
              'Bộ limited qua tháng là hết bán, vật phẩm thường trực '
              'chưa đủ kim cương thì đợt sau tích tiếp vẫn mua được.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: Color(0xFF065F5B),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CabinetItem extends StatelessWidget {
  const _CabinetItem({
    required this.asset,
    required this.label,
    required this.owned,
    required this.canBuy,
    required this.onBuy,
  });

  final String asset;
  final String label;
  final bool owned;
  final bool canBuy;
  final VoidCallback onBuy;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 104,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(asset, width: 92, height: 92, fit: BoxFit.contain),
          const SizedBox(height: 6),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontFamily: 'Nunito',
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Color(0xFF5A3A10),
            ),
          ),
          const SizedBox(height: 6),
          SizedBox(
            height: 40,
            child: owned
                ? const Chip(
                    avatar: Icon(Icons.check, size: 16),
                    label: Text('Đã có'),
                  )
                : ElevatedButton(
                    onPressed: canBuy ? onBuy : null,
                    child: const Text('Đổi'),
                  ),
          ),
        ],
      ),
    );
  }
}

/// Sao vàng lấp lánh quanh đảo, nhấp nháy theo thời gian.
class _SparklePainter extends CustomPainter {
  const _SparklePainter({required this.t});

  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = const Color(0xFFFFD94D);
    for (var i = 0; i < 26; i++) {
      final seed = i * 37.7;
      final x = (math.sin(seed) * 0.5 + 0.5) * size.width;
      final y = (math.cos(seed * 1.3) * 0.5 + 0.5) * size.height * 0.82;
      final phase = (t * 2 + i * 0.37) % 1.0;
      final r = 2 + 4 * math.sin(phase * math.pi);
      if (r <= 0.5) continue;
      paint.color = const Color(0xFFFFD94D)
          .withOpacity(0.35 + 0.65 * math.sin(phase * math.pi));
      final path = Path()
        ..moveTo(x, y - r * 2)
        ..lineTo(x + r * 0.6, y - r * 0.6)
        ..lineTo(x + r * 2, y)
        ..lineTo(x + r * 0.6, y + r * 0.6)
        ..lineTo(x, y + r * 2)
        ..lineTo(x - r * 0.6, y + r * 0.6)
        ..lineTo(x - r * 2, y)
        ..lineTo(x - r * 0.6, y - r * 0.6)
        ..close();
      canvas.drawPath(path, paint);
    }
  }

  @override
  bool shouldRepaint(_SparklePainter oldDelegate) => oldDelegate.t != t;
}
