import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_providers.dart';
import '../services/asset_pack_service.dart';
import '../services/data_update_service.dart';
import '../services/event_sync_service.dart';
import '../services/stats_event_logic.dart';
import '../services/profile_logic.dart';
import '../widgets/asset_download_view.dart';
import '../widgets/mascot.dart';
import 'create_profile_screen.dart';
import 'home_screen.dart';
import 'profile_picker_screen.dart';

/// Màn hình chờ: khởi tạo DB, nạp dữ liệu, rồi vào Home.
/// Nếu dữ liệu lỗi ở debug mode thì hiện lỗi rõ ràng.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key, this.homeBuilder});

  /// Màn vào sau splash/chọn bé. Null = Home thật; test tiêm màn
  /// giả để kiểm chứng luồng chọn hồ sơ không dựng cả bản đồ.
  final WidgetBuilder? homeBuilder;

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  String? _error;

  /// Đang ở màn tải gói asset (phase event).
  bool _downloadingAssets = false;
  AssetDownloadProgress? _assetProgress;
  String? _assetError;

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
        // Log thống kê: mở app (theo hồ sơ đang dùng) + đẩy hàng
        // đợi sự kiện tồn từ các lượt trước.
        for (final p in profiles) {
          if (p.id == activeId) {
            logEventsAndSync(db, [
              buildAppOpenEvent(
                profile: EventProfile(id: p.id, name: p.name, grade: p.grade),
              ),
            ]);
          }
        }
      }
      final soundOn = await db.isSoundOn();
      ref.read(soundOnProvider.notifier).state = soundOn;
      ref.read(soundServiceProvider).enabled = soundOn;
      ref.read(reduceEffectsProvider.notifier).state =
          await db.isReduceEffects();
      final musicOn = await db.isMusicEnabled();
      ref.read(musicOnProvider.notifier).state = musicOn;
      ref.read(soundServiceProvider).musicEnabled = musicOn;
      ref.read(hapticsOnProvider.notifier).state = await db.isHapticsEnabled();
      ref.read(allowSkipProvider.notifier).state =
          await db.isAllowSkipQuestion();
      ref.read(minigameTimerProvider.notifier).state =
          await db.isMinigameTimer();
      ref.read(tipReadSecondsProvider.notifier).state =
          await db.tipReadSeconds();
      // Chưa chốt chuỗi/nhiệm vụ ở đây: có từ 2 hồ sơ thì phải
      // chờ bé chọn đúng hồ sơ của mình rồi mới chốt cho bé đó
      // (switchProfile trong màn chọn bé). Một hồ sơ thì chốt ở
      // nhánh vào thẳng bên dưới.
      // Phase event: gói asset (ảnh + nhạc) trên máy đã đủ dùng thì
      // vào Home NGAY, kiểm tra/tải gói mới chạy nền (không chờ
      // mạng — trước đây mỗi lần mở app đều chờ manifest từ máy
      // 92, ngoài mạng Tailscale là splash treo hàng chục giây).
      // Chưa có gói dùng được (cài mới / gói hỏng) mới ở lại màn
      // tải chờ tải xong.
      final assetService = ref.read(assetPackServiceProvider);
      if (!await assetService.prepareForSplash()) {
        final ok = await _downloadAssets(assetService);
        if (!ok) return; // ở lại màn tải, chờ bấm Thử lại
      }
      if (!mounted) return;
      // Từ 2 hồ sơ trở lên: hiện màn chọn bé ngay lúc vào app.
      // Chọn xong switchProfile chốt nhiệm vụ/chuỗi + kiểm tra dữ
      // liệu theo đúng lớp của bé đó rồi mới vào Home (popup Tip
      // ở Home cũng theo bé vừa chọn).
      if (profiles.length >= 2 && activeId != null) {
        // Giữ Navigator trước khi thay splash: callback chọn bé
        // chạy lúc splash đã unmounted, không dùng context của nó.
        final navigator = Navigator.of(context);
        navigator.pushReplacement(
          MaterialPageRoute(
            builder: (_) => ProfilePickerScreen(
              profiles: profiles,
              lastUsedProfileId: activeId,
              onSelected: widget.homeBuilder == null
                  ? null
                  : () {
                      navigator.pushReplacement(
                        MaterialPageRoute(builder: widget.homeBuilder!),
                      );
                    },
            ),
          ),
        );
        return;
      }
      // Một hồ sơ: vào thẳng như cũ, chốt chuỗi + nhiệm vụ hôm nay
      // cho bé đó. Chưa có hồ sơ thì tạo hồ sơ lần đầu (switchProfile
      // trong màn tạo sẽ chốt ngày).
      if (activeId != null) {
        ref.read(dayStartInfoProvider.notifier).state =
            await ref.read(questServiceProvider).ensureToday();
      }
      await ref.read(islandsProvider.future);
      // Kiểm tra bài học mới ở nền, không chặn vào app. Có bản mới thì
      // nạp lại dữ liệu và báo ở màn hình chính. Chỉ tải đảo thuộc
      // lớp của hồ sơ đang chọn (Đợt 4 bước 2).
      var activeGrade = 5;
      var activeName = '';
      for (final p in profiles) {
        if (p.id == activeId) {
          activeGrade = p.grade;
          activeName = p.name;
        }
      }
      checkAndUpdateData(
              null, ref.read(databaseProvider), activeGrade, activeName)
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
          builder: (context) => profiles.isEmpty
              ? const CreateProfileScreen(isFirst: true)
              : (widget.homeBuilder?.call(context) ?? const HomeScreen()),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = '$e');
    }
  }

  /// Chạy tải gói asset, cập nhật tiến trình lên màn hình. Trả true
  /// khi gói dùng được (mới tải xong hoặc gói cũ vẫn tốt).
  Future<bool> _downloadAssets(AssetPackService service) async {
    setState(() {
      _downloadingAssets = true;
      _assetProgress = null;
      _assetError = null;
    });
    final result = await service.ensureAssets(onProgress: (p) {
      if (mounted) setState(() => _assetProgress = p);
    });
    if (!mounted) return result.ready;
    if (result.ready) {
      setState(() => _downloadingAssets = false);
      return true;
    }
    setState(() {
      _assetError = result.errors.isEmpty
          ? 'Chưa tải xong hình ảnh. Kiểm tra mạng rồi thử lại nhé!'
          : result.errors.first;
    });
    return false;
  }

  Future<void> _retryAssets() async {
    final ok = await _downloadAssets(ref.read(assetPackServiceProvider));
    if (ok && mounted) _init();
  }

  @override
  Widget build(BuildContext context) {
    if (_downloadingAssets) {
      return Scaffold(
        backgroundColor: const Color(0xFFFFF8E1),
        body: AssetDownloadView(
          progress: _assetProgress,
          errorText: _assetError,
          onRetry: _assetError == null ? null : _retryAssets,
        ),
      );
    }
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
