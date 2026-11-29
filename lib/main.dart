import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'providers/app_providers.dart';
import 'screens/splash_screen.dart';
import 'services/quest_logic.dart';
import 'widgets/update_checker.dart';

final navigatorKey = GlobalKey<NavigatorState>();

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Portrait là chính (theo SPEC mục 10).
  SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  runApp(const ProviderScope(child: ToanLop5App()));
}

class ToanLop5App extends ConsumerStatefulWidget {
  const ToanLop5App({super.key});

  @override
  ConsumerState<ToanLop5App> createState() => _ToanLop5AppState();
}

class _ToanLop5AppState extends ConsumerState<ToanLop5App>
    with WidgetsBindingObserver {
  final _dayTracker = DayTracker();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// App sống qua đêm trong nền thì lúc quay lại không qua màn chờ,
  /// nên phải chốt lại ngày ở đây: tạo nhiệm vụ mới + chốt chuỗi
  /// ngày, rồi làm mới giao diện.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    if (!_dayTracker.dayChanged(DateTime.now())) return;
    _rolloverDay();
  }

  Future<void> _rolloverDay() async {
    try {
      ref.read(dayStartInfoProvider.notifier).state =
          await ref.read(questServiceProvider).ensureToday();
      ref.read(progressRefreshProvider.notifier).state++;
    } catch (_) {
      // Lỗi chốt ngày không được làm sập app; lần mở sau sẽ thử lại.
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Đảo toán học',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF00897B),
          secondary: const Color(0xFFF57C00),
        ),
        useMaterial3: true,
        // Nunito đã kèm trong assets/fonts; nếu font lỗi thì Flutter
        // tự rơi về font hệ thống, app vẫn chạy.
        fontFamily: 'Nunito',
        // Baloo 2 cho tiêu đề và số lớn (SPEC mục 1).
        textTheme: const TextTheme(
          displayLarge: TextStyle(fontFamily: 'Baloo2'),
          displayMedium: TextStyle(fontFamily: 'Baloo2'),
          displaySmall: TextStyle(fontFamily: 'Baloo2'),
          headlineLarge: TextStyle(fontFamily: 'Baloo2'),
          headlineMedium: TextStyle(fontFamily: 'Baloo2'),
          headlineSmall: TextStyle(fontFamily: 'Baloo2'),
          titleLarge: TextStyle(fontFamily: 'Baloo2'),
          titleMedium: TextStyle(fontFamily: 'Baloo2'),
        ),
        elevatedButtonTheme: ElevatedButtonThemeData(
          style: ElevatedButton.styleFrom(
            minimumSize: const Size(48, 48),
            textStyle: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ),
      home: UpdateChecker(
        navigatorKey: navigatorKey,
        child: const SplashScreen(),
      ),
    );
  }
}
