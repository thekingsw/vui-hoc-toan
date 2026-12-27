import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../game/treasure_logic.dart';
import '../services/treasure_schedule.dart';
import 'treasure_exam_screen.dart';

/// Màn Đảo Kho Báu riêng (anh chốt hướng 26/12/2026): vào được
/// từ khi bắt đầu đếm ngược 7 ngày cuối tháng, đếm ngược kết
/// thúc (ngày thi) thuyền mới bấm vào thi được. Vào đảo có lớp
/// sương mù tan dần. Phần đề thi nối sau khi soạn xong bài
/// luyện tập (anh dặn để đề thi lại).
class TreasureIslandScreen extends StatefulWidget {
  const TreasureIslandScreen({super.key, this.fetchSchedule = true});

  /// false khi chụp golden/test: dùng lịch mặc định, không gọi mạng.
  final bool fetchSchedule;

  @override
  State<TreasureIslandScreen> createState() => _TreasureIslandScreenState();
}

class _TreasureIslandScreenState extends State<TreasureIslandScreen>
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
                      // Nút thi TEST câu giả cho anh kiểm chứng luồng
                      // bất cứ lúc nào; không tính thành tích thật.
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
