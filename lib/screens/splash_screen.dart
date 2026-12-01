import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_providers.dart';
import '../services/data_update_service.dart';
import '../services/profile_logic.dart';
import '../widgets/mascot.dart';
import 'create_profile_screen.dart';
import 'home_screen.dart';

/// Màn hình chờ: khởi tạo DB, nạp dữ liệu, rồi vào Home.
/// Nếu dữ liệu lỗi ở debug mode thì hiện lỗi rõ ràng.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final db = ref.read(databaseProvider);
      await db.db; // Tạo bảng + seed đảo 1.
      // Đợt 4: nạp hồ sơ đang dùng trước mọi số liệu theo bé.
      final profiles = await db.profiles();
      final activeId = resolveActiveProfileId(
        profiles: profiles,
        savedId: await db.savedActiveProfileId(),
      );
      if (activeId != null) {
        db.activeProfileId = activeId;
        ref.read(activeProfileIdProvider.notifier).state = activeId;
      }
      final soundOn = await db.isSoundOn();
      ref.read(soundOnProvider.notifier).state = soundOn;
      ref.read(soundServiceProvider).enabled = soundOn;
      ref.read(reduceEffectsProvider.notifier).state =
          await db.isReduceEffects();
      final musicOn = await db.isMusicEnabled();
      ref.read(musicOnProvider.notifier).state = musicOn;
      ref.read(soundServiceProvider).musicEnabled = musicOn;
      ref.read(hapticsOnProvider.notifier).state =
          await db.isHapticsEnabled();
      ref.read(allowSkipProvider.notifier).state =
          await db.isAllowSkipQuestion();
      ref.read(minigameTimerProvider.notifier).state =
          await db.isMinigameTimer();
      // F2: chốt chuỗi + 3 nhiệm vụ hôm nay (chỉ khi đã có hồ sơ;
      // cài mới chưa có hồ sơ thì chốt sau khi tạo hồ sơ lần đầu).
      if (activeId != null) {
        ref.read(dayStartInfoProvider.notifier).state =
            await ref.read(questServiceProvider).ensureToday();
      }
      await ref.read(islandsProvider.future);
      // Kiểm tra bài học mới ở nền, không chặn vào app. Có bản mới thì
      // nạp lại dữ liệu và báo ở màn hình chính. Chỉ tải đảo thuộc
      // lớp của hồ sơ đang chọn (Đợt 4 bước 2).
      var activeGrade = 5;
      for (final p in profiles) {
        if (p.id == activeId) activeGrade = p.grade;
      }
      checkAndUpdateData(null, ref.read(databaseProvider), activeGrade)
          .then((result) {
        if (result.newBottleMessages > 0) {
          ref.read(progressRefreshProvider.notifier).state++;
        }
        if (!result.hasUpdates) return;
        ref.invalidate(islandsProvider);
        ref.read(dataUpdateNoticeProvider.notifier).state =
            'Có bài học mới vừa được cập nhật!';
      }).catchError((_) {});
      if (!mounted) return;
      // Chưa có hồ sơ nào (cài mới): tạo hồ sơ lần đầu rồi mới vào
      // bản đồ. Nâng cấp từ bản cũ thì migration đã tự tạo hồ sơ 1.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => profiles.isEmpty
              ? const CreateProfileScreen(isFirst: true)
              : const HomeScreen(),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E1),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const MascotWidget(mood: MascotMood.excited, size: 140),
              const SizedBox(height: 24),
              const Text(
                'Đảo toán học',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFFE65100),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Học Toán lớp 5 mà chơi!',
                style: TextStyle(fontSize: 18, color: Colors.brown),
              ),
              const SizedBox(height: 32),
              if (_error == null)
                const CircularProgressIndicator()
              else
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.red),
                  ),
                  child: Text(
                    'Không mở được app:\n$_error',
                    style: const TextStyle(color: Colors.red),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
