import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/app_providers.dart';
import '../services/asset_pack_service.dart';
import '../services/data_update_service.dart';
import '../services/event_sync_service.dart';
import '../services/stats_event_logic.dart';
import '../services/profile_logic.dart';
import '../services/update_service.dart';
import '../widgets/asset_download_view.dart';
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

  /// Mốc mở màn đầu: giữ tối thiểu 3 giây cho bé nhìn slogan +
  /// thanh loading chạy hết, trong lúc đó kiểm tra cập nhật app
  /// và gói bài Soạn bài (anh chốt 20/12).
  final DateTime _startedAt = DateTime.now();

  Future<void> _holdSplash([Future<void>? checks]) async {
    final elapsed = DateTime.now().difference(_startedAt);
    final remain = const Duration(seconds: 3) - elapsed;
    await Future.wait([
      if (remain > Duration.zero) Future<void>.delayed(remain),
      if (checks != null)
        checks.then<void>((_) {}).timeout(const Duration(seconds: 5),
            onTimeout: () {}),
    ]);
  }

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
        // Giữ màn đầu đủ 3 giây, kiểm tra cập nhật app trong lúc
        // chờ; gói bài kiểm sau khi bé chọn hồ sơ (theo lớp bé).
        await _holdSplash(checkForUpdate().then((_) {}).catchError((_) {}));
        // Đang hiện hộp thoại/tải bản mới thì ở lại splash chờ
        // tải xong, không chuyển màn làm hủy tải giữa chừng.
        await waitWhileUpdating();
        if (!mounted) return;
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
      // Giữ màn đầu đủ 3 giây; trong lúc đó kiểm tra cập nhật app
      // và tải gói bài Soạn bài luôn (trần chờ 5 giây, mạng chậm
      // thì vào game trước, không treo màn đầu).
      await _holdSplash(Future.wait([
        checkForUpdate().then((_) {}).catchError((_) {}),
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
        }).catchError((_) {}),
      ]));
      await waitWhileUpdating();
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
    // Màn đầu game anh chốt 20/12: ảnh slogan "Rảo bước đảo xinh,
    // rinh đầy kiến thức" toàn màn hình, trước khi chọn hồ sơ.
    return Scaffold(
      backgroundColor: const Color(0xFF7EC8F7),
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/splash_slogan.webp',
            fit: BoxFit.cover,
            alignment: Alignment.center,
          ),
          // Thanh loading chạy thật đè đúng thanh vẽ sẵn trong ảnh
          // (anh chốt 20/12): khung gỗ bo tròn, phần xanh chạy dần,
          // ngôi sao ở đầu thanh.
          if (_error == null)
            Builder(
              builder: (context) {
                // Ảnh gốc 756x1344, khung gỗ vẽ sẵn ở x 70..686,
                // y 1198..1262. Ảnh hiển thị BoxFit.cover nên phải
                // tính tỉ lệ phóng + phần cắt để thanh đè đúng khung
                // trên mọi tỉ lệ màn hình (anh báo lệch 23/12).
                final size = MediaQuery.sizeOf(context);
                final scaleW = size.width / 756;
                final scaleH = size.height / 1344;
                final scale = scaleW > scaleH ? scaleW : scaleH;
                final offsetX = (size.width - 756 * scale) / 2;
                final offsetY = (size.height - 1344 * scale) / 2;
                return Positioned(
                  left: offsetX + 70 * scale,
                  top: offsetY + 1198 * scale,
                  width: 616 * scale,
                  height: 64 * scale,
                  child: const _SplashLoadingBar(),
                );
              },
            ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 28,
            child: _error == null
                ? const SizedBox.shrink()
                : Container(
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
          ),
        ],
      ),
    );
  }
}

/// Thanh loading màn đầu: xanh chạy dần lặp lại, sao ở đầu thanh.
class _SplashLoadingBar extends StatefulWidget {
  const _SplashLoadingBar();

  @override
  State<_SplashLoadingBar> createState() => _SplashLoadingBarState();
}

class _SplashLoadingBarState extends State<_SplashLoadingBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 3),
  )..forward();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: const Color(0xFF8D5A2B),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF6D4218), width: 2),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 6, offset: Offset(0, 2)),
        ],
      ),
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_controller.value);
          return LayoutBuilder(
            builder: (context, constraints) {
              final fillWidth = constraints.maxWidth * (0.08 + 0.92 * t);
              return Stack(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF5D3A17),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  Container(
                    width: fillWidth,
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFF7ED957), Color(0xFF38B000)],
                      ),
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  Positioned(
                    left: (fillWidth - 22).clamp(0, constraints.maxWidth - 22),
                    top: 0,
                    bottom: 0,
                    child: const Icon(
                      Icons.star,
                      color: Color(0xFFFFD93D),
                      size: 22,
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
