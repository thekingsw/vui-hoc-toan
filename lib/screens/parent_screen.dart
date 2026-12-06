import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/island_catalog.dart';
import '../providers/app_providers.dart';
import '../services/badge_service.dart';
import '../services/data_update_service.dart';
import '../services/database_service.dart';
import '../services/quest_logic.dart';
import '../services/quest_service.dart';
import '../services/profile_logic.dart';
import '../services/review_logic.dart';
import '../services/skill_logic.dart';
import '../theme/game_theme.dart';
import '../widgets/profile_form.dart';
import '../widgets/profile_picker.dart';
import 'create_profile_screen.dart';
import 'emote_test_screen.dart';
import 'sound_test_screen.dart';

/// Góc phụ huynh tối giản (MVP):
/// - Khóa PIN 4 số (mặc định 1234, đổi được ngay trong màn này).
/// - Mở khóa tay từng đảo (không cần đạt sao).
/// - Reset tiến độ (không đổi PIN).
/// - Bật/tắt âm thanh.
/// Thống kê, chủ đề yếu, giới hạn giờ/ngày là giai đoạn 3.
class ParentScreen extends ConsumerStatefulWidget {
  const ParentScreen({super.key});

  @override
  ConsumerState<ParentScreen> createState() => _ParentScreenState();
}

class _ParentScreenState extends ConsumerState<ParentScreen> {
  final _pinController = TextEditingController();
  bool _unlocked = false;
  String? _error;
  int? _dataVersion;
  bool _checkingData = false;

  /// Bé đang được chọn để xem thống kê trong góc phụ huynh.
  /// null = bé đang chơi. Chọn bé ở đây KHÔNG đổi hồ sơ đang
  /// chơi của app; setting toàn cục (âm thanh, nhạc, rung, giảm
  /// hiệu ứng, bỏ qua câu hỏi, tính giờ mini game, PIN) dùng
  /// chung cho mọi bé.
  int? _viewProfileId;

  @override
  void initState() {
    super.initState();
    currentDataVersion().then((v) {
      if (mounted) setState(() => _dataVersion = v);
    });
  }

  Future<void> _grantCoins(int amount, int profileId, String name) async {
    final db = ref.read(databaseProvider);
    await db.addCoins(amount, profileId: profileId);
    ref.invalidate(coinsProvider);
    final total = await db.coins(profileId: profileId);
    if (!mounted) return;
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
          content:
              Text('Đã cộng $amount xu cho $name. Tổng hiện tại: $total xu.')),
    );
  }

  Future<void> _checkDataUpdate() async {
    setState(() => _checkingData = true);
    final messenger = ScaffoldMessenger.of(context);
    // Chỉ tải đảo thuộc lớp của hồ sơ đang chọn (Đợt 4 bước 2).
    final profile = await ref.read(activeProfileProvider.future);
    final result = await checkAndUpdateData(
        null, ref.read(databaseProvider), profile?.grade ?? 5,
        profile?.name ?? '');
    if (!mounted) return;
    setState(() {
      _checkingData = false;
      _dataVersion = result.currentVersion;
    });
    if (result.hasUpdates) {
      ref.invalidate(islandsProvider);
      messenger.showSnackBar(
        SnackBar(
            content: Text(
                'Đã cập nhật bài học mới (phiên bản dữ liệu ${result.currentVersion}).')),
      );
    } else if (result.errors.isNotEmpty) {
      messenger.showSnackBar(
        SnackBar(content: Text(result.errors.first)),
      );
    } else {
      messenger.showSnackBar(
        const SnackBar(content: Text('Dữ liệu bài học đã là bản mới nhất.')),
      );
    }
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _checkPin() async {
    final db = ref.read(databaseProvider);
    final ok = await db.verifyPin(_pinController.text.trim());
    setState(() {
      if (ok) {
        _unlocked = true;
        _error = null;
      } else {
        _error = 'PIN chưa đúng, thử lại nhé.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!_unlocked) {
      return Scaffold(
        appBar: AppBar(title: const Text('Góc phụ huynh')),
        body: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Nhập PIN 4 số để vào Góc phụ huynh.',
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _pinController,
                keyboardType: TextInputType.number,
                obscureText: true,
                maxLength: 4,
                style: const TextStyle(fontSize: 24, letterSpacing: 8),
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  hintText: '••••',
                  counterText: '',
                ),
                onSubmitted: (_) => _checkPin(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, style: const TextStyle(color: Colors.red)),
              ],
              const SizedBox(height: 16),
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: _checkPin,
                  child: const Text('Mở khóa', style: TextStyle(fontSize: 19)),
                ),
              ),
            ],
          ),
        ),
      );
    }

    final soundOn = ref.watch(soundOnProvider);
    // Bé được chọn để xem thống kê (mặc định là bé đang chơi).
    final profiles = ref.watch(profilesProvider).valueOrNull ?? const [];
    final activeId = ref.watch(activeProfileIdProvider);
    final viewProfile = profiles.isEmpty
        ? null
        : profiles.firstWhere(
            (p) => p.id == (_viewProfileId ?? activeId),
            orElse: () => profiles.first,
          );
    final viewId = viewProfile?.id ?? activeId;
    final viewGrade = viewProfile?.grade ?? 5;
    final viewName = viewProfile?.name ?? 'bé';

    return Scaffold(
      appBar: AppBar(title: const Text('Góc phụ huynh')),
      body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              ProfilePicker(
                profiles: profiles,
                activeId: activeId,
                viewId: viewId,
                onPick: (id) => setState(() => _viewProfileId = id),
              ),
              const SizedBox(height: 16),
              const _ProfileManager(),
              const SizedBox(height: 16),
              _LearningOverview(
                  key: ValueKey('learn-$viewId'),
                  profileId: viewId,
                  grade: viewGrade),
              const SizedBox(height: 16),
              _QuestOverview(
                  key: ValueKey('quest-$viewId'), profileId: viewId),
              const SizedBox(height: 16),
              _SkillAccuracyTable(
                  key: ValueKey('skill-$viewId'), profileId: viewId),
              const Divider(),
              SwitchListTile(
                title: const Text('Âm thanh',
                    style: TextStyle(fontSize: 18)),
                value: soundOn,
                onChanged: (value) async {
                  final db = ref.read(databaseProvider);
                  ref.read(soundOnProvider.notifier).state = value;
                  ref.read(soundServiceProvider).enabled = value;
                  await db.setSoundOn(value);
                },
              ),
              SwitchListTile(
                title: const Text('Giảm hiệu ứng',
                    style: TextStyle(fontSize: 18)),
                subtitle: const Text(
                    'Tắt pháo giấy, giảm chuyển động cho máy yếu'),
                value: ref.watch(reduceEffectsProvider),
                onChanged: (value) async {
                  final db = ref.read(databaseProvider);
                  ref.read(reduceEffectsProvider.notifier).state = value;
                  await db.setReduceEffects(value);
                },
              ),
              SwitchListTile(
                title: const Text('Nhạc nền',
                    style: TextStyle(fontSize: 18)),
                subtitle: const Text(
                    'Nhạc nhẹ ở bản đồ và màn đảo, tắt khi làm bài'),
                value: ref.watch(musicOnProvider),
                onChanged: (value) async {
                  final db = ref.read(databaseProvider);
                  ref.read(musicOnProvider.notifier).state = value;
                  ref.read(soundServiceProvider).musicEnabled = value;
                  await db.setMusicEnabled(value);
                },
              ),
              SwitchListTile(
                title: const Text('Rung',
                    style: TextStyle(fontSize: 18)),
                subtitle: const Text(
                    'Rung nhẹ khi chạm đáp án, trả lời đúng/sai'),
                value: ref.watch(hapticsOnProvider),
                onChanged: (value) async {
                  final db = ref.read(databaseProvider);
                  ref.read(hapticsOnProvider.notifier).state = value;
                  await db.setHapticsEnabled(value);
                },
              ),
              SwitchListTile(
                title: const Text('Cho phép bỏ qua câu hỏi',
                    style: TextStyle(fontSize: 18)),
                subtitle: const Text(
                    'Hiện nút «Câu tiếp» để xem trước câu hỏi mà không '
                    'cần trả lời — câu bỏ qua không tính sai, không ghi '
                    'vào tiến độ (dành cho phụ huynh)'),
                value: ref.watch(allowSkipProvider),
                onChanged: (value) async {
                  final db = ref.read(databaseProvider);
                  ref.read(allowSkipProvider.notifier).state = value;
                  await db.setAllowSkipQuestion(value);
                },
              ),
              SwitchListTile(
                title: const Text('Tính giờ mini game',
                    style: TextStyle(fontSize: 18)),
                subtitle: const Text(
                    'Sân chơi có thanh thời gian; hết giờ thì dừng lượt, '
                    'câu chưa làm không tính sai'),
                value: ref.watch(minigameTimerProvider),
                onChanged: (value) async {
                  final db = ref.read(databaseProvider);
                  ref.read(minigameTimerProvider.notifier).state = value;
                  await db.setMinigameTimer(value);
                },
              ),
              ListTile(
                title: const Text('Thử âm thanh',
                    style: TextStyle(fontSize: 18)),
                subtitle: const Text(
                    'Nghe trước cả bộ âm thanh và chỉnh âm lượng nhạc nền'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const SoundTestScreen()),
                ),
              ),
              ListTile(
                title: const Text('Thử hoạt cảnh',
                    style: TextStyle(fontSize: 18)),
                subtitle: const Text(
                    'Xem trước mọi trạng thái và hoạt cảnh của linh vật'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const EmoteTestScreen()),
                ),
              ),
              FutureBuilder<int>(
                key: ValueKey('coins-$viewId'),
                future: ref.read(databaseProvider).coins(profileId: viewId),
                builder: (context, snap) => ListTile(
                  title: const Text('Cộng xu thử nghiệm',
                      style: TextStyle(fontSize: 18)),
                  subtitle: Text(
                      'Xu hiện tại của $viewName: ${snap.data ?? '...'}. '
                      'Cộng xu để phụ huynh test mua đồ trong cửa hàng, '
                      'không ảnh hưởng luật kiếm xu của bé.'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                child: Row(
                  children: [
                    for (final amount in [100, 500, 1000])
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: OutlinedButton(
                            onPressed: () =>
                                _grantCoins(amount, viewId, viewName),
                            child: Text('+$amount xu'),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const Divider(),
              ListTile(
                title: const Text('Dữ liệu bài học',
                    style: TextStyle(fontSize: 18)),
                subtitle: Text(
                    'Phiên bản dữ liệu: ${_dataVersion ?? '...'}. Bài học mới được tải về qua mạng, không cần cài lại app.'),
                trailing: _checkingData
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 3),
                      )
                    : const Icon(Icons.cloud_download_outlined),
                onTap: _checkingData ? null : _checkDataUpdate,
              ),
              const Divider(),
              ListTile(
                title: const Text('Đổi PIN phụ huynh',
                    style: TextStyle(fontSize: 18)),
                subtitle: const Text('Đặt PIN 4 số mới thay cho PIN mặc định'),
                trailing: const Icon(Icons.chevron_right),
                onTap: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  final newPin = await showDialog<String>(
                    context: context,
                    builder: (ctx) {
                      final c1 = TextEditingController();
                      final c2 = TextEditingController();
                      String? err;
                      return StatefulBuilder(
                        builder: (ctx, setLocal) => AlertDialog(
                          title: const Text('Đổi PIN'),
                          content: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextField(
                                controller: c1,
                                keyboardType: TextInputType.number,
                                obscureText: true,
                                maxLength: 4,
                                decoration: const InputDecoration(
                                  labelText: 'PIN mới (4 số)',
                                  counterText: '',
                                ),
                              ),
                              TextField(
                                controller: c2,
                                keyboardType: TextInputType.number,
                                obscureText: true,
                                maxLength: 4,
                                decoration: const InputDecoration(
                                  labelText: 'Nhập lại PIN mới',
                                  counterText: '',
                                ),
                              ),
                              if (err != null) ...[
                                const SizedBox(height: 8),
                                Text(err!,
                                    style:
                                        const TextStyle(color: Colors.red)),
                              ],
                            ],
                          ),
                          actions: [
                            TextButton(
                              onPressed: () => Navigator.of(ctx).pop(),
                              child: const Text('Hủy'),
                            ),
                            TextButton(
                              onPressed: () {
                                final a = c1.text.trim();
                                final b = c2.text.trim();
                                if (!RegExp(r'^\d{4}$').hasMatch(a)) {
                                  setLocal(
                                      () => err = 'PIN phải gồm đúng 4 số.');
                                } else if (a != b) {
                                  setLocal(() =>
                                      err = 'Hai lần nhập chưa khớp nhau.');
                                } else {
                                  Navigator.of(ctx).pop(a);
                                }
                              },
                              child: const Text('Lưu PIN mới'),
                            ),
                          ],
                        ),
                      );
                    },
                  );
                  if (newPin != null) {
                    final db = ref.read(databaseProvider);
                    await db.setPin(newPin);
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Đã đổi PIN.')),
                    );
                  }
                },
              ),
              const Divider(),
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Text(
                  'Mở khóa tay từng đảo',
                  style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                ),
              ),
              FutureBuilder<Map<String, IslandProgress>>(
                key: ValueKey('unlock-$viewId'),
                future: ref
                    .read(databaseProvider)
                    .allIslandProgress(profileId: viewId),
                builder: (context, snap) {
                  final progress = snap.data ?? const {};
                  return Column(
                    children: [
                      for (final meta in catalogForGrade(viewGrade))
                        SwitchListTile(
                          title: Text(meta.title),
                          subtitle: Text(
                              'Sao tốt nhất: ${progress[meta.id]?.bestStars ?? 0} / 3'),
                          value: progress[meta.id]?.unlocked ??
                              meta.order == 1,
                          onChanged: (value) async {
                            final db = ref.read(databaseProvider);
                            await db.setParentUnlock(meta.id, value,
                                profileId: viewId);
                            ref.read(progressRefreshProvider.notifier).state++;
                            setState(() {});
                          },
                        ),
                    ],
                  );
                },
              ),
              const Divider(),
              const SizedBox(height: 8),
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.shade400,
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () async {
                    final messenger = ScaffoldMessenger.of(context);
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: Text('Reset tiến độ của $viewName?'),
                        content: Text(
                            'Toàn bộ tiến độ, sao và nhật ký trả lời của $viewName sẽ bị xóa. Đảo đầu tiên sẽ mở lại từ đầu. Bé khác không bị ảnh hưởng.'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            child: const Text('Hủy'),
                          ),
                          TextButton(
                            onPressed: () => Navigator.of(ctx).pop(true),
                            child: const Text('Xóa hết'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      final db = ref.read(databaseProvider);
                      await db.resetProgress(profileId: viewId);
                      ref.read(progressRefreshProvider.notifier).state++;
                      setState(() {});
                      messenger.showSnackBar(
                        SnackBar(
                            content:
                                Text('Đã reset tiến độ của $viewName.')),
                      );
                    }
                  },
                  child: const Text('Reset tiến độ',
                      style: TextStyle(fontSize: 19)),
                ),
              ),
              const SizedBox(height: 16),
            ],
      ),
    );
  }
}

/// Quản lý hồ sơ bé (Đợt 4): tạo thêm, sửa tên/lớp/giới tính,
/// xóa hồ sơ (xác nhận; không xóa được hồ sơ cuối cùng).
class _ProfileManager extends ConsumerWidget {
  const _ProfileManager();

  Future<void> _editProfile(
      BuildContext context, WidgetRef ref, ChildProfile profile) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Sửa hồ sơ'),
        content: SizedBox(
          width: 360,
          child: ProfileForm(
            initialName: profile.name,
            initialGrade: profile.grade,
            initialGender: profile.gender,
            submitLabel: 'Lưu',
            onSubmit: (name, grade, gender) async {
              await ref.read(databaseProvider).updateProfile(
                    profile.id,
                    name: name,
                    grade: grade,
                    gender: gender,
                  );
              // Tên/lớp vừa đổi: đẩy lại danh sách hồ sơ lên web
              // Soạn bài để combobox người nhận thư cập nhật theo.
              await syncProfilesToServer(ref.read(databaseProvider));
              ref.read(progressRefreshProvider.notifier).state++;
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
          ),
        ),
      ),
    );
  }

  Future<void> _deleteProfile(
      BuildContext context, WidgetRef ref, ChildProfile profile) async {
    final messenger = ScaffoldMessenger.of(context);
    final profiles = await ref.read(databaseProvider).profiles();
    if (!context.mounted) return;
    if (!canDeleteProfile(totalProfiles: profiles.length)) {
      messenger.showSnackBar(
        const SnackBar(
            content: Text('Phải còn ít nhất một hồ sơ, chưa xóa được.')),
      );
      return;
    }
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Xóa hồ sơ của ${profile.name}?'),
        content: const Text(
            'Toàn bộ tiến độ, xu, huy hiệu và đồ của bé này sẽ bị xóa. '
            'Hồ sơ của bé khác không bị ảnh hưởng.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Xóa hồ sơ'),
          ),
        ],
      ),
    );
    if (confirm != true) return;
    final db = ref.read(databaseProvider);
    final activeId = ref.read(activeProfileIdProvider);
    final deleted = await db.deleteProfile(profile.id);
    if (!deleted) {
      messenger.showSnackBar(
        const SnackBar(
            content: Text('Phải còn ít nhất một hồ sơ, chưa xóa được.')),
      );
      return;
    }
    // Hồ sơ vừa xóa: đẩy lại danh sách lên web Soạn bài để
    // combobox người nhận thư không còn tên bé này.
    await syncProfilesToServer(db);
    final nextActive = activeProfileAfterDelete(
      profiles: profiles,
      deletedId: profile.id,
      activeId: activeId,
    );
    if (nextActive != null && nextActive != activeId) {
      await switchProfile(ref, nextActive);
    } else {
      ref.read(progressRefreshProvider.notifier).state++;
    }
    messenger.showSnackBar(
      SnackBar(content: Text('Đã xóa hồ sơ của ${profile.name}.')),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(profilesProvider).valueOrNull ?? const [];
    final activeId = ref.watch(activeProfileIdProvider);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GameColors.seaLight, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: GameColors.seaDeep.withOpacity(0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.family_restroom, color: GameColors.seaDeep, size: 24),
              SizedBox(width: 8),
              Text('Hồ sơ của bé',
                  style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: GameColors.ink)),
            ],
          ),
          const SizedBox(height: 8),
          for (final profile in profiles)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                profile.isGirl ? Icons.face_3 : Icons.face,
                color: GameColors.seaDeep,
                size: 30,
              ),
              title: Text(
                profile.id == activeId
                    ? '${profile.name} (đang chơi)'
                    : profile.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                  'Lớp ${profile.grade} · ${profile.isGirl ? 'Bé gái' : 'Bé trai'}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit_outlined),
                    tooltip: 'Sửa hồ sơ',
                    onPressed: () => _editProfile(context, ref, profile),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline),
                    tooltip: 'Xóa hồ sơ',
                    onPressed: () => _deleteProfile(context, ref, profile),
                  ),
                ],
              ),
            ),
          const SizedBox(height: 8),
          SizedBox(
            height: 56,
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const CreateProfileScreen()),
              ),
              icon: const Icon(Icons.person_add_outlined),
              label: const Text('Thêm hồ sơ bé',
                  style: TextStyle(fontSize: 17)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Bảng theo dõi học tập (Đợt B): hoạt động 7 ngày, hộp ôn,
/// kỹ năng yếu → mạnh, sao từng đảo.
/// Chuỗi ngày + nhiệm vụ hôm nay (F2) — phụ huynh xem nhanh.
/// Bảng độ chính xác theo kỹ năng (DESIGN F4.6): cửa sổ 20 câu gần
/// nhất, kỹ năng yếu nhất gắn nhãn «Cần ôn thêm».
class _SkillAccuracyTable extends ConsumerWidget {
  const _SkillAccuracyTable({super.key, required this.profileId});

  final int profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return FutureBuilder(
      future: Future.wait([
        ref.read(badgeServiceProvider).skills(),
        db.skillWindows(profileId: profileId),
      ]),
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final skills = snap.data![0] as Map<String, SkillInfo>;
        final windows = snap.data![1] as Map<String, List<(int, bool)>>;
        final rows = <(String, double, int)>[];
        for (final e in windows.entries) {
          if (e.value.isEmpty) continue;
          final correct = e.value.where((x) => x.$2).length;
          rows.add((e.key, correct / e.value.length, e.value.length));
        }
        if (rows.isEmpty) return const SizedBox.shrink();
        rows.sort((a, b) => a.$2.compareTo(b.$2));
        final weakest = rows.first.$1;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Độ chính xác theo kỹ năng (20 câu gần nhất)',
                    style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontWeight: FontWeight.w700,
                        fontSize: 18)),
                const SizedBox(height: 12),
                for (final r in rows) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          skills[r.$1]?.name ?? prettySkillName(r.$1),
                          style: const TextStyle(fontFamily: 'Nunito'),
                        ),
                      ),
                      if (r.$1 == weakest)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: GameColors.accent,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Text('Cần ôn thêm',
                              style: TextStyle(
                                  fontFamily: 'Nunito',
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.white)),
                        ),
                      const SizedBox(width: 8),
                      Text('${(r.$2 * 100).round()}%',
                          style: const TextStyle(
                              fontFamily: 'Nunito',
                              fontWeight: FontWeight.w700)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  LinearProgressIndicator(
                    value: r.$2,
                    minHeight: 10,
                    borderRadius: BorderRadius.circular(5),
                    color: r.$2 >= 0.8
                        ? GameColors.correct
                        : (r.$2 >= 0.6
                            ? GameColors.accent
                            : GameColors.wrongSoft),
                    backgroundColor: GameColors.fog,
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuestOverview extends ConsumerWidget {
  const _QuestOverview({super.key, required this.profileId});

  final int profileId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final questService = ref.watch(questServiceProvider);
    return FutureBuilder(
      future: Future.wait([
        questService.streakStateFor(profileId),
        questService.todayQuestsFor(profileId),
      ]),
      builder: (context, snap) {
        final streak = snap.hasData ? snap.data![0] as StreakState : null;
        final quests =
            snap.hasData ? snap.data![1] as List<QuestView> : const [];
        return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GameColors.seaLight, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: GameColors.seaDeep.withOpacity(0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Chuỗi ngày & nhiệm vụ',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          Text(
            streak == null
                ? 'Chưa có dữ liệu chuỗi.'
                : 'Chuỗi hiện tại: ${streak.current} ngày · kỷ lục: '
                    '${streak.best} ngày',
            style: const TextStyle(fontSize: 15),
          ),
          const SizedBox(height: 8),
          if (quests.isEmpty)
            const Text('Hôm nay chưa có nhiệm vụ.',
                style: TextStyle(fontSize: 15))
          else
            for (final q in quests)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  children: [
                    Icon(
                      q.claimed
                          ? Icons.check_circle
                          : (q.done
                              ? Icons.card_giftcard
                              : Icons.radio_button_unchecked),
                      size: 20,
                      color: q.claimed
                          ? GameColors.correct
                          : GameColors.seaDeep,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(q.title,
                          style: const TextStyle(fontSize: 15)),
                    ),
                    Text('${q.progress}/${q.target}',
                        style: const TextStyle(fontSize: 14)),
                  ],
                ),
              ),
        ],
      ),
        );
      },
    );
  }
}

class _LearningOverview extends ConsumerWidget {
  const _LearningOverview(
      {super.key, required this.profileId, required this.grade});

  final int profileId;
  final int grade;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final db = ref.watch(databaseProvider);
    return FutureBuilder(
      future: Future.wait([
        db.recentActivity(profileId: profileId),
        db.dueReviewCount(profileId: profileId),
        db.skillStats(profileId: profileId),
        db.allIslandProgress(profileId: profileId),
      ]),
      builder: (context, snap) {
        final activity = snap.hasData
            ? snap.data![0] as ({int total, int correct})
            : (total: 0, correct: 0);
        final due = snap.hasData ? snap.data![1] as int : 0;
        final skills = List<SkillStat>.of(
            snap.hasData ? snap.data![2] as List<SkillStat> : const [])
          ..sort((a, b) => a.accuracy.compareTo(b.accuracy));
        final progress = snap.hasData
            ? snap.data![3] as Map<String, IslandProgress>
            : const <String, IslandProgress>{};
        final accuracyText = activity.total == 0
            ? 'chưa có dữ liệu'
            : '${(activity.correct * 100 / activity.total).round()}% đúng';

        return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: GameColors.seaLight, width: 2.5),
        boxShadow: [
          BoxShadow(
            color: GameColors.seaDeep.withOpacity(0.12),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.insights, color: GameColors.seaDeep, size: 24),
              SizedBox(width: 8),
              Text('Theo dõi học tập',
                  style: TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: GameColors.ink)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _statTile(
                  icon: Icons.calendar_month_outlined,
                  value: '${activity.total} câu',
                  label: '7 ngày qua · $accuracyText',
                  color: GameColors.seaDeep,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _statTile(
                  icon: Icons.replay_outlined,
                  value: '$due câu',
                  label: 'đến hạn ôn lại',
                  color: GameColors.accent,
                ),
              ),
            ],
          ),
          if (skills.isNotEmpty) ...[
            const SizedBox(height: 16),
            const Text('Kỹ năng',
                style: TextStyle(
                    fontFamily: 'Baloo2',
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: GameColors.ink)),
            const SizedBox(height: 2),
            Text('Yếu nhất ở trên — ưu tiên luyện trước',
                style: TextStyle(
                    fontSize: 13,
                    color: GameColors.ink.withOpacity(0.65))),
            const SizedBox(height: 8),
            for (final s in skills)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            prettySkillName(s.skill),
                            style: const TextStyle(
                                fontFamily: 'Baloo2',
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: GameColors.ink),
                          ),
                        ),
                        Text(
                          '${(s.accuracy * 100).round()}% · ${s.correct}/${s.total} câu',
                          style: TextStyle(
                              fontSize: 13,
                              color: GameColors.ink.withOpacity(0.65)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: s.accuracy,
                        minHeight: 10,
                        backgroundColor:
                            GameColors.seaLight.withOpacity(0.25),
                        valueColor: AlwaysStoppedAnimation(
                          s.accuracy < 0.5
                              ? GameColors.wrongSoft
                              : s.accuracy < 0.8
                                  ? GameColors.accent
                                  : GameColors.correct,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          const SizedBox(height: 14),
          const Text('Sao từng đảo',
              style: TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: GameColors.ink)),
          const SizedBox(height: 8),
          for (final meta in catalogForGrade(grade))
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  Expanded(child: Text(meta.title)),
                  for (var i = 0; i < 3; i++)
                    Icon(
                      Icons.star,
                      size: 18,
                      color: i < (progress[meta.id]?.bestStars ?? 0)
                          ? const Color(0xFFFFCA28)
                          : GameColors.mystery.withOpacity(0.35),
                    ),
                ],
              ),
            ),
        ],
      ),
        );
      },
    );
  }

  Widget _statTile({
    required IconData icon,
    required String value,
    required String label,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.45), width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Text(
                value,
                style: TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: GameColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.5,
              color: GameColors.ink.withOpacity(0.7),
            ),
          ),
        ],
      ),
    );
  }
}
