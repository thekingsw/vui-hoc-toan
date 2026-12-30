import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/island_catalog.dart';
import '../providers/app_providers.dart';
import '../services/badge_service.dart';
import '../services/data_update_service.dart';
import '../services/database_service.dart';
import '../services/focus_lock_service.dart';
import '../services/quest_logic.dart';
import '../services/quest_service.dart';
import '../services/profile_logic.dart';
import '../services/skill_logic.dart';
import '../theme/game_theme.dart';
import '../widgets/profile_form.dart';
import '../widgets/profile_picker.dart';
import 'create_profile_screen.dart';
import 'emote_test_screen.dart';
import 'review_screen.dart';
import 'sound_test_screen.dart';

// Thang chữ dùng chung trong góc phụ huynh (theo skill ui_ux_pro_max:
// MỘT cỡ chữ cho một loại nội dung, không thu nhỏ riêng chữ dài).
const _titleStyle = TextStyle(
    fontFamily: 'Baloo2',
    fontSize: 20,
    fontWeight: FontWeight.bold,
    color: GameColors.ink);
const _subTitleStyle = TextStyle(
    fontFamily: 'Baloo2',
    fontSize: 16,
    fontWeight: FontWeight.bold,
    color: GameColors.ink);
const _bodyStyle =
    TextStyle(fontFamily: 'Nunito', fontSize: 15, color: GameColors.ink);
const _numberStyle = TextStyle(
    fontFamily: 'Baloo2',
    fontSize: 18,
    fontWeight: FontWeight.bold,
    color: GameColors.ink);
const _captionStyle =
    TextStyle(fontFamily: 'Nunito', fontSize: 13, color: GameColors.ink);

/// Định dạng số có phân tách hàng nghìn (1.234.567), theo luật skill.
String _formatNumber(int value) {
  final s = value.abs().toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write('.');
    buf.write(s[i]);
  }
  return value < 0 ? '-$buf' : buf.toString();
}

/// Khung thẻ trắng dùng chung cho các mục trong góc phụ huynh.
BoxDecoration _parentCardDecoration() => BoxDecoration(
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
    );

/// Góc phụ huynh (bố cục 3 tab):
/// - Khóa PIN 4 số (mặc định 1234, đổi được ngay trong màn này).
/// - Thẻ tóm tắt cố định đầu trang: xu · chuỗi ngày · 7 ngày qua ·
///   nhiệm vụ hôm nay.
/// - Tab Học tập: 3 kỹ năng yếu nhất, hộp ôn đến hạn, sao từng đảo
///   (gộp công tắc mở khóa tay), chuỗi ngày & nhiệm vụ.
/// - Tab Kỹ năng: bảng độ chính xác 20 câu gần nhất (bản duy nhất).
/// - Tab Hồ sơ & Cài đặt: hồ sơ, công tắc, thử âm thanh/hoạt cảnh,
///   cộng xu thử nghiệm, dữ liệu, đổi PIN, vùng nguy hiểm (reset).
class ParentScreen extends ConsumerStatefulWidget {
  const ParentScreen({super.key});

  @override
  ConsumerState<ParentScreen> createState() => _ParentScreenState();
}

const _tabLearn = 0;
const _tabSkills = 1;
const _tabSettings = 2;

class _ParentScreenState extends ConsumerState<ParentScreen> {
  final _pinController = TextEditingController();
  bool _unlocked = false;
  String? _error;
  int? _dataVersion;
  bool _checkingData = false;

  /// Tab đang mở: 0 Học tập · 1 Kỹ năng · 2 Hồ sơ & Cài đặt.
  int _tab = _tabLearn;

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
    final result = await checkAndUpdateData(null, ref.read(databaseProvider),
        profile?.grade ?? 5, profile?.name ?? '');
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
          _SummaryCard(key: ValueKey('summary-$viewId'), profileId: viewId),
          const SizedBox(height: 16),
          SegmentedButton<int>(
            segments: const <ButtonSegment<int>>[
              ButtonSegment<int>(
                value: _tabLearn,
                icon: Icon(Icons.school_outlined),
                label: Text('Học tập'),
              ),
              ButtonSegment<int>(
                value: _tabSkills,
                icon: Icon(Icons.insights_outlined),
                label: Text('Kỹ năng'),
              ),
              ButtonSegment<int>(
                value: _tabSettings,
                icon: Icon(Icons.settings_outlined),
                label: Text('Hồ sơ & Cài đặt'),
              ),
            ],
            selected: <int>{_tab},
            onSelectionChanged: (s) => setState(() => _tab = s.first),
            style: const ButtonStyle(
              tapTargetSize: MaterialTapTargetSize.padded,
            ),
          ),
          const SizedBox(height: 16),
          if (_tab == _tabLearn) ...[
            _TopSkills(
              key: ValueKey('topskills-$viewId'),
              profileId: viewId,
              onSeeAll: () => setState(() => _tab = _tabSkills),
            ),
            const SizedBox(height: 16),
            _DueReviewRow(key: ValueKey('due-$viewId'), profileId: viewId),
            const SizedBox(height: 16),
            _IslandUnlockTile(
              key: ValueKey('islands-$viewId'),
              profileId: viewId,
              grade: viewGrade,
            ),
            const SizedBox(height: 16),
            _QuestOverview(key: ValueKey('quest-$viewId'), profileId: viewId),
          ],
          if (_tab == _tabSkills)
            _SkillAccuracyTable(
                key: ValueKey('skill-$viewId'), profileId: viewId),
          if (_tab == _tabSettings) ...[
            const _ProfileManager(),
            const SizedBox(height: 16),
            _buildSettingsCard(soundOn),
            const SizedBox(height: 16),
            const _FocusGuardCard(),
            const SizedBox(height: 16),
            _buildTipReadCard(),
            const SizedBox(height: 16),
            _GrantCoinsCard(
              key: ValueKey('grant-$viewId'),
              profileId: viewId,
              viewName: viewName,
              onGrant: (amount) => _grantCoins(amount, viewId, viewName),
            ),
            const SizedBox(height: 16),
            _buildDataAndPinCard(),
            const SizedBox(height: 16),
            _buildDangerZone(viewId, viewName),
          ],
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  /// Nhóm «Âm thanh & hiển thị»: 6 công tắc + 2 dòng thử.
  Widget _buildSettingsCard(bool soundOn) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _parentCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Âm thanh & hiển thị', style: _titleStyle),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Âm thanh', style: _bodyStyle),
            value: soundOn,
            onChanged: (value) async {
              final db = ref.read(databaseProvider);
              ref.read(soundOnProvider.notifier).state = value;
              ref.read(soundServiceProvider).enabled = value;
              await db.setSoundOn(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Giảm hiệu ứng', style: _bodyStyle),
            subtitle: const Text('Tắt pháo giấy, giảm chuyển động cho máy yếu',
                style: _captionStyle),
            value: ref.watch(reduceEffectsProvider),
            onChanged: (value) async {
              final db = ref.read(databaseProvider);
              ref.read(reduceEffectsProvider.notifier).state = value;
              await db.setReduceEffects(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Nhạc nền', style: _bodyStyle),
            subtitle: const Text(
                'Nhạc nhẹ ở bản đồ và màn đảo, tắt khi làm bài',
                style: _captionStyle),
            value: ref.watch(musicOnProvider),
            onChanged: (value) async {
              final db = ref.read(databaseProvider);
              ref.read(musicOnProvider.notifier).state = value;
              ref.read(soundServiceProvider).musicEnabled = value;
              await db.setMusicEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Rung', style: _bodyStyle),
            subtitle: const Text('Rung nhẹ khi chạm đáp án, trả lời đúng/sai',
                style: _captionStyle),
            value: ref.watch(hapticsOnProvider),
            onChanged: (value) async {
              final db = ref.read(databaseProvider);
              ref.read(hapticsOnProvider.notifier).state = value;
              await db.setHapticsEnabled(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Cho phép bỏ qua câu hỏi', style: _bodyStyle),
            subtitle: const Text(
                'Hiện nút «Câu tiếp» để xem trước câu hỏi mà không '
                'cần trả lời — câu bỏ qua không tính sai, không ghi '
                'vào tiến độ (dành cho phụ huynh)',
                style: _captionStyle),
            value: ref.watch(allowSkipProvider),
            onChanged: (value) async {
              final db = ref.read(databaseProvider);
              ref.read(allowSkipProvider.notifier).state = value;
              await db.setAllowSkipQuestion(value);
            },
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Tính giờ mini game', style: _bodyStyle),
            subtitle: const Text(
                'Sân chơi có thanh thời gian; hết giờ thì dừng lượt, '
                'câu chưa làm không tính sai',
                style: _captionStyle),
            value: ref.watch(minigameTimerProvider),
            onChanged: (value) async {
              final db = ref.read(databaseProvider);
              ref.read(minigameTimerProvider.notifier).state = value;
              await db.setMinigameTimer(value);
            },
          ),
          const Divider(),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Thử âm thanh', style: _bodyStyle),
            subtitle: const Text(
                'Nghe trước cả bộ âm thanh và chỉnh âm lượng nhạc nền',
                style: _captionStyle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SoundTestScreen()),
            ),
          ),
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Thử hoạt cảnh', style: _bodyStyle),
            subtitle: const Text(
                'Xem trước mọi trạng thái và hoạt cảnh của linh vật',
                style: _captionStyle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const EmoteTestScreen()),
            ),
          ),
        ],
      ),
    );
  }

  /// Thời gian chờ đóng popup «Mẹo hay hôm nay» lúc mở app.
  /// -1 = tự động theo độ dài mẹo (tối đa 60 giây), 0 = không
  /// chờ, >0 = cố định số giây cho cả popup.
  Widget _buildTipReadCard() {
    final selected = ref.watch(tipReadSecondsProvider);
    const options = <(int, String)>[
      (-1, 'Tự động'),
      (0, 'Không chờ'),
      (5, '5 giây'),
      (10, '10 giây'),
      (15, '15 giây'),
      (20, '20 giây'),
      (30, '30 giây'),
    ];
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _parentCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Thời gian đọc mẹo hay', style: _titleStyle),
          const SizedBox(height: 4),
          const Text(
            'Thời gian chờ trước khi đóng được popup mẹo lúc mở app. '
            'Tự động tính theo độ dài mẹo, tối đa 60 giây.',
            style: _captionStyle,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final option in options)
                ChoiceChip(
                  label: Text(option.$2, style: _bodyStyle),
                  selected: selected == option.$1,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                  onSelected: (_) async {
                    ref.read(tipReadSecondsProvider.notifier).state = option.$1;
                    await ref
                        .read(databaseProvider)
                        .setTipReadSeconds(option.$1);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// Dữ liệu bài học + đổi PIN phụ huynh.
  Widget _buildDataAndPinCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _parentCardDecoration(),
      child: Column(
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Dữ liệu bài học', style: _bodyStyle),
            subtitle: Text(
                'Phiên bản dữ liệu: ${_dataVersion ?? '...'}. Bài học mới được tải về qua mạng, không cần cài lại app.',
                style: _captionStyle),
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
            contentPadding: EdgeInsets.zero,
            title: const Text('Đổi PIN phụ huynh', style: _bodyStyle),
            subtitle: const Text('Đặt PIN 4 số mới thay cho PIN mặc định',
                style: _captionStyle),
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
                                style: const TextStyle(color: Colors.red)),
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
                              setLocal(() => err = 'PIN phải gồm đúng 4 số.');
                            } else if (a != b) {
                              setLocal(
                                  () => err = 'Hai lần nhập chưa khớp nhau.');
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
          const ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text('PIN của các bé', style: _bodyStyle),
            subtitle: Text(
                'Mỗi bé một PIN 4 số, mặc định 1111, bé tự đổi được '
                'ở màn chọn hồ sơ. Bé quên PIN thì đặt lại về 1111 ở đây.',
                style: _captionStyle),
          ),
          Builder(builder: (context) {
            final profiles =
                ref.watch(profilesProvider).valueOrNull ?? const [];
            return Column(
              children: [
                for (final profile in profiles)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.lock_outline),
                    title: Text('PIN của ${profile.name}',
                        style: _bodyStyle),
                    subtitle: Text('Lớp ${profile.grade}',
                        style: _captionStyle),
                    trailing: OutlinedButton(
                      key: ValueKey('parent-reset-pin-${profile.id}'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await ref
                            .read(databaseProvider)
                            .resetChildPin(profile.id);
                        messenger.showSnackBar(SnackBar(
                            content: Text(
                                'Đã đặt lại PIN của ${profile.name} về 1111.')));
                      },
                      child: const Text('Đặt lại về 1111'),
                    ),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }

  /// Vùng nguy hiểm: reset tiến độ (dialog xác nhận giữ nguyên).
  Widget _buildDangerZone(int viewId, String viewName) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.red.shade300, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Vùng nguy hiểm',
              style: _subTitleStyle.copyWith(color: Colors.red.shade700)),
          const SizedBox(height: 12),
          SizedBox(
            height: 56,
            width: double.infinity,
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
                    SnackBar(content: Text('Đã reset tiến độ của $viewName.')),
                  );
                }
              },
              child:
                  const Text('Reset tiến độ', style: TextStyle(fontSize: 19)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Cộng xu thử nghiệm (đóng mặc định): 3 nút +100/+500/+1000 xu.
/// Future số xu giữ trong state để không tạo future mới mỗi build.
class _GrantCoinsCard extends ConsumerStatefulWidget {
  const _GrantCoinsCard(
      {super.key,
      required this.profileId,
      required this.viewName,
      required this.onGrant});

  final int profileId;
  final String viewName;
  final Future<void> Function(int amount) onGrant;

  @override
  ConsumerState<_GrantCoinsCard> createState() => _GrantCoinsCardState();
}

class _GrantCoinsCardState extends ConsumerState<_GrantCoinsCard> {
  late Future<int> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(_GrantCoinsCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) _future = _load();
  }

  Future<int> _load() =>
      ref.read(databaseProvider).coins(profileId: widget.profileId);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _parentCardDecoration(),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: const Text('Cộng xu thử nghiệm', style: _titleStyle),
        children: [
          FutureBuilder<int>(
            future: _future,
            builder: (context, snap) => Text(
              'Xu hiện tại của ${widget.viewName}: '
              '${snap.data == null ? '...' : _formatNumber(snap.data!)}. '
              'Cộng xu để phụ huynh test mua đồ trong cửa hàng, '
              'không ảnh hưởng luật kiếm xu của bé.',
              style: _captionStyle,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final amount in [100, 500, 1000])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: SizedBox(
                      height: 48,
                      child: OutlinedButton(
                        onPressed: () async {
                          await widget.onGrant(amount);
                          setState(() => _future = _load());
                        },
                        child: Text('+$amount xu'),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Thẻ tóm tắt 4 ô 2×2, hiện trên cả 3 tab: xu hiện tại · chuỗi ngày
/// (hiện tại/kỷ lục) · câu 7 ngày qua + % đúng · nhiệm vụ hôm nay.
/// Future nạp dữ liệu được giữ trong state (chỉ nạp lại khi đổi bé)
/// để FutureBuilder không tạo future mới mỗi lần build — nếu không
/// mỗi lần future xong lại build → future mới → lặp vô hạn.
class _SummaryCard extends ConsumerStatefulWidget {
  const _SummaryCard({super.key, required this.profileId});

  final int profileId;

  @override
  ConsumerState<_SummaryCard> createState() => _SummaryCardState();
}

class _SummaryCardState extends ConsumerState<_SummaryCard> {
  late Future<List<Object?>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(_SummaryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) _future = _load();
  }

  Future<List<Object?>> _load() {
    final db = ref.read(databaseProvider);
    final questService = ref.read(questServiceProvider);
    return Future.wait([
      db.coins(profileId: widget.profileId),
      db.recentActivity(profileId: widget.profileId),
      questService.streakStateFor(widget.profileId),
      questService.todayQuestsFor(widget.profileId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _future,
      builder: (context, snap) {
        final coins = snap.hasData ? snap.data![0] as int : null;
        final activity =
            snap.hasData ? snap.data![1] as ({int total, int correct}) : null;
        final streak = snap.hasData ? snap.data![2] as StreakState : null;
        final quests = snap.hasData ? snap.data![3] as List<QuestView> : null;
        final accuracy = activity == null || activity.total == 0
            ? null
            : (activity.correct * 100 / activity.total).round();
        final questsDone = quests?.where((q) => q.done).length;
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: _parentCardDecoration(),
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: _summaryCell(
                      icon: Icons.monetization_on_outlined,
                      value: coins == null ? '…' : _formatNumber(coins),
                      label: 'xu hiện tại',
                      color: GameColors.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _summaryCell(
                      icon: Icons.local_fire_department_outlined,
                      value: streak == null ? '…' : '${streak.current} ngày',
                      label: streak == null
                          ? 'chuỗi ngày'
                          : 'chuỗi · kỷ lục ${streak.best} ngày',
                      color: Colors.deepOrange,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _summaryCell(
                      icon: Icons.calendar_month_outlined,
                      value: activity == null ? '…' : '${activity.total} câu',
                      label: accuracy == null
                          ? '7 ngày qua · chưa có dữ liệu'
                          : '7 ngày qua · $accuracy% đúng',
                      color: GameColors.seaDeep,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _summaryCell(
                      icon: Icons.checklist_outlined,
                      value: questsDone == null || quests == null
                          ? '…'
                          : '$questsDone/${quests.length}',
                      label: 'nhiệm vụ hôm nay',
                      color: GameColors.correct,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _summaryCell({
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
              Expanded(
                child: Text(value, style: _numberStyle, maxLines: 1),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(label, style: _captionStyle, maxLines: 2),
        ],
      ),
    );
  }
}

/// Hàng kỹ năng (tên + % + thanh ngang), dùng chung cho bảng đầy đủ
/// và top 3 kỹ năng yếu nhất.
class _SkillRow extends StatelessWidget {
  const _SkillRow({
    required this.name,
    required this.accuracy,
    required this.total,
    required this.isWeakest,
  });

  final String name;
  final double accuracy;
  final int total;
  final bool isWeakest;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(name, style: _bodyStyle),
            ),
            if (isWeakest)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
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
            Text('${(accuracy * 100).round()}%', style: _numberStyle),
          ],
        ),
        const SizedBox(height: 4),
        LinearProgressIndicator(
          value: accuracy,
          minHeight: 10,
          borderRadius: BorderRadius.circular(5),
          color: accuracy >= 0.8
              ? GameColors.correct
              : (accuracy >= 0.6 ? GameColors.accent : GameColors.wrongSoft),
          backgroundColor: GameColors.fog,
        ),
        const SizedBox(height: 10),
      ],
    );
  }
}

/// Tính hàng kỹ năng từ cửa sổ 20 câu gần nhất, yếu nhất ở trên.
/// (id, độ chính xác, số câu).
List<(String, double, int)> _windowSkillRows(
    Map<String, List<(int, bool)>> windows) {
  final rows = <(String, double, int)>[];
  for (final e in windows.entries) {
    if (e.value.isEmpty) continue;
    final correct = e.value.where((x) => x.$2).length;
    rows.add((e.key, correct / e.value.length, e.value.length));
  }
  rows.sort((a, b) => a.$2.compareTo(b.$2));
  return rows;
}

/// 3 kỹ năng yếu nhất (tab Học tập) + đường dẫn sang tab Kỹ năng.
class _TopSkills extends ConsumerStatefulWidget {
  const _TopSkills(
      {super.key, required this.profileId, required this.onSeeAll});

  final int profileId;
  final VoidCallback onSeeAll;

  @override
  ConsumerState<_TopSkills> createState() => _TopSkillsState();
}

class _TopSkillsState extends ConsumerState<_TopSkills> {
  late Future<List<Object?>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(_TopSkills oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) _future = _load();
  }

  Future<List<Object?>> _load() {
    final db = ref.read(databaseProvider);
    return Future.wait([
      ref.read(badgeServiceProvider).skills(),
      db.skillWindows(profileId: widget.profileId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _future,
      builder: (context, snap) {
        final skills =
            snap.hasData ? snap.data![0] as Map<String, SkillInfo> : null;
        final rows = snap.hasData
            ? _windowSkillRows(snap.data![1] as Map<String, List<(int, bool)>>)
            : <(String, double, int)>[];
        final top = rows.take(3).toList();
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: _parentCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Kỹ năng yếu nhất', style: _titleStyle),
              const SizedBox(height: 2),
              const Text('Yếu nhất ở trên — ưu tiên luyện trước',
                  style: _captionStyle),
              const SizedBox(height: 12),
              if (top.isEmpty)
                const Text(
                    'Chưa có dữ liệu kỹ năng — bé làm bài xong sẽ hiện ở đây.',
                    style: _captionStyle)
              else
                for (var i = 0; i < top.length; i++)
                  _SkillRow(
                    name:
                        skills?[top[i].$1]?.name ?? prettySkillName(top[i].$1),
                    accuracy: top[i].$2,
                    total: top[i].$3,
                    isWeakest: i == 0,
                  ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  style: TextButton.styleFrom(
                    tapTargetSize: MaterialTapTargetSize.padded,
                  ),
                  onPressed: widget.onSeeAll,
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Xem tất cả kỹ năng',
                          style: TextStyle(
                              fontFamily: 'Nunito',
                              fontSize: 15,
                              fontWeight: FontWeight.w700)),
                      Icon(Icons.chevron_right, size: 20),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// «Đến hạn ôn lại: N câu» + nút mở hộp ôn (tab Học tập).
class _DueReviewRow extends ConsumerStatefulWidget {
  const _DueReviewRow({super.key, required this.profileId});

  final int profileId;

  @override
  ConsumerState<_DueReviewRow> createState() => _DueReviewRowState();
}

class _DueReviewRowState extends ConsumerState<_DueReviewRow> {
  late Future<int> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(_DueReviewRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) _future = _load();
  }

  Future<int> _load() =>
      ref.read(databaseProvider).dueReviewCount(profileId: widget.profileId);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _parentCardDecoration(),
      child: FutureBuilder<int>(
        future: _future,
        builder: (context, snap) {
          final due = snap.data ?? 0;
          return Row(
            children: [
              const Icon(Icons.replay_outlined,
                  color: GameColors.accent, size: 24),
              const SizedBox(width: 12),
              Expanded(
                child: Text('Đến hạn ôn lại: $due câu', style: _bodyStyle),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const ReviewScreen()),
                ),
                child: const Text('Xem hộp ôn',
                    style: TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 15,
                        fontWeight: FontWeight.w700)),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// «Sao từng đảo» (đóng mặc định) gộp công tắc mở khóa tay vào cùng
/// dòng với sao — thay mục mở khóa tay riêng ở cuối trang trước đây.
class _IslandUnlockTile extends ConsumerStatefulWidget {
  const _IslandUnlockTile(
      {super.key, required this.profileId, required this.grade});

  final int profileId;
  final int grade;

  @override
  ConsumerState<_IslandUnlockTile> createState() => _IslandUnlockTileState();
}

class _IslandUnlockTileState extends ConsumerState<_IslandUnlockTile> {
  late Future<Map<String, IslandProgress>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(_IslandUnlockTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) _future = _load();
  }

  Future<Map<String, IslandProgress>> _load() =>
      ref.read(databaseProvider).allIslandProgress(profileId: widget.profileId);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _parentCardDecoration(),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        childrenPadding: EdgeInsets.zero,
        title: const Text('Sao từng đảo', style: _titleStyle),
        children: [
          FutureBuilder<Map<String, IslandProgress>>(
            future: _future,
            builder: (context, snap) {
              final progress = snap.data ?? const {};
              return Column(
                children: [
                  for (final meta in catalogForGrade(widget.grade))
                    Row(
                      children: [
                        Expanded(child: Text(meta.title, style: _bodyStyle)),
                        for (var i = 0; i < 3; i++)
                          Icon(
                            Icons.star,
                            size: 18,
                            color: i < (progress[meta.id]?.bestStars ?? 0)
                                ? const Color(0xFFFFCA28)
                                : GameColors.mystery.withOpacity(0.35),
                          ),
                        const SizedBox(width: 4),
                        Switch(
                          value: progress[meta.id]?.unlocked ?? meta.order == 1,
                          onChanged: (value) async {
                            final db = ref.read(databaseProvider);
                            await db.setParentUnlock(meta.id, value,
                                profileId: widget.profileId);
                            ref.read(progressRefreshProvider.notifier).state++;
                            setState(() => _future = _load());
                          },
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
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
      decoration: _parentCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.family_restroom, color: GameColors.seaDeep, size: 24),
              SizedBox(width: 8),
              Text('Hồ sơ của bé', style: _titleStyle),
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
                MaterialPageRoute(builder: (_) => const CreateProfileScreen()),
              ),
              icon: const Icon(Icons.person_add_outlined),
              label:
                  const Text('Thêm hồ sơ bé', style: TextStyle(fontSize: 17)),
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
/// Đây là BẢN DUY NHẤT của danh sách kỹ năng đầy đủ trong góc
/// phụ huynh (tab Kỹ năng).
class _SkillAccuracyTable extends ConsumerStatefulWidget {
  const _SkillAccuracyTable({super.key, required this.profileId});

  final int profileId;

  @override
  ConsumerState<_SkillAccuracyTable> createState() =>
      _SkillAccuracyTableState();
}

class _SkillAccuracyTableState extends ConsumerState<_SkillAccuracyTable> {
  late Future<List<Object?>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(_SkillAccuracyTable oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) _future = _load();
  }

  Future<List<Object?>> _load() {
    final db = ref.read(databaseProvider);
    return Future.wait([
      ref.read(badgeServiceProvider).skills(),
      db.skillWindows(profileId: widget.profileId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _future,
      builder: (context, snap) {
        if (!snap.hasData) return const SizedBox.shrink();
        final skills = snap.data![0] as Map<String, SkillInfo>;
        final rows =
            _windowSkillRows(snap.data![1] as Map<String, List<(int, bool)>>);
        if (rows.isEmpty) return const SizedBox.shrink();
        final weakest = rows.first.$1;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Độ chính xác theo kỹ năng (20 câu gần nhất)',
                    style: _titleStyle),
                const SizedBox(height: 12),
                for (final r in rows)
                  _SkillRow(
                    name: skills[r.$1]?.name ?? prettySkillName(r.$1),
                    accuracy: r.$2,
                    total: r.$3,
                    isWeakest: r.$1 == weakest,
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _QuestOverview extends ConsumerStatefulWidget {
  const _QuestOverview({super.key, required this.profileId});

  final int profileId;

  @override
  ConsumerState<_QuestOverview> createState() => _QuestOverviewState();
}

class _QuestOverviewState extends ConsumerState<_QuestOverview> {
  late Future<List<Object?>> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  @override
  void didUpdateWidget(_QuestOverview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.profileId != widget.profileId) _future = _load();
  }

  Future<List<Object?>> _load() {
    final questService = ref.read(questServiceProvider);
    return Future.wait([
      questService.streakStateFor(widget.profileId),
      questService.todayQuestsFor(widget.profileId),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder(
      future: _future,
      builder: (context, snap) {
        final streak = snap.hasData ? snap.data![0] as StreakState : null;
        final quests =
            snap.hasData ? snap.data![1] as List<QuestView> : const [];
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: _parentCardDecoration(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Chuỗi ngày & nhiệm vụ', style: _titleStyle),
              const SizedBox(height: 8),
              Text(
                streak == null
                    ? 'Chưa có dữ liệu chuỗi.'
                    : 'Chuỗi hiện tại: ${streak.current} ngày · kỷ lục: '
                        '${streak.best} ngày',
                style: _bodyStyle,
              ),
              const SizedBox(height: 8),
              if (quests.isEmpty)
                const Text('Hôm nay chưa có nhiệm vụ.', style: _bodyStyle)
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
                          child: Text(q.title, style: _bodyStyle),
                        ),
                        Text('${q.progress}/${q.target}',
                            style: _bodyStyle.copyWith(
                                fontWeight: FontWeight.w700)),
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

/// Thẻ «Khóa cứng khi làm bài»: trạng thái 2 quyền (vẽ trên ứng
/// dụng khác + truy cập dữ liệu sử dụng) + nút mở đúng trang Cài
/// đặt để phụ huynh cấp một lần (cơ chế mới 13/12/2026, bỏ Trợ
/// năng vì app ngân hàng chặn). Đang làm bài mà bé switch sang app
/// máy tính thì màn che hiện + app tự kéo về; ngoài giờ làm bài
/// máy dùng bình thường.
class _FocusGuardCard extends StatefulWidget {
  const _FocusGuardCard();

  @override
  State<_FocusGuardCard> createState() => _FocusGuardCardState();
}

class _FocusGuardCardState extends State<_FocusGuardCard>
    with WidgetsBindingObserver {
  LockStatus? _status;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Quay lại từ Cài đặt cấp quyền thì kiểm tra lại trạng thái.
    if (state == AppLifecycleState.resumed) _refresh();
  }

  Future<void> _refresh() async {
    final status = await FocusLockService.lockStatus();
    if (mounted) setState(() => _status = status);
  }

  Widget _permissionRow({
    required String label,
    required bool granted,
    required VoidCallback onOpenSettings,
  }) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              '$label: ${granted ? 'đã cấp ✅' : 'chưa cấp ⚠️'}',
              style: _bodyStyle,
            ),
          ),
          if (!granted)
            SizedBox(
              height: 48,
              child: ElevatedButton(
                onPressed: onOpenSettings,
                child: const Text('Cấp quyền',
                    style: TextStyle(fontSize: 16)),
              ),
            ),
        ],
      ),
    );
  }

  String _statusLines(LockStatus s) {
    final pkg =
        s.lastForegroundPkg.isEmpty ? '(chưa ghi nhận)' : s.lastForegroundPkg;
    final hiddenAt = s.lastOverlayHiddenAtMs > 0
        ? DateTime.fromMillisecondsSinceEpoch(s.lastOverlayHiddenAtMs)
        : null;
    final hiddenText = hiddenAt == null
        ? ''
        : '\nGỡ màn che gần nhất: '
            '${hiddenAt.hour.toString().padLeft(2, '0')}:'
            '${hiddenAt.minute.toString().padLeft(2, '0')}:'
            '${hiddenAt.second.toString().padLeft(2, '0')}';
    return 'Gác cổng: ${s.serviceRunning ? 'đang chạy' : 'chưa chạy'}'
        '${s.active ? ' · đang khóa (trong bài)' : ''}\n'
        'App tiền cảnh cuối: $pkg\n'
        'Số lần hiện màn che: ${s.overlayCount} · '
        'số lần gỡ: ${s.overlayHideCount} · '
        'số lần kéo về: ${s.pullBackCount}'
        '$hiddenText'
        '${s.overlayShown ? '\nMàn che đang hiện 🦊' : ''}';
  }

  @override
  Widget build(BuildContext context) {
    final status = _status;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: _parentCardDecoration(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Khóa cứng khi làm bài', style: _titleStyle),
          const SizedBox(height: 8),
          Text(
            status == null
                ? 'Đang kiểm tra trạng thái…'
                : status.ready
                    ? 'Đã sẵn sàng ✅ Đang làm bài mà bé switch sang '
                        'app khác (máy tính…) là màn che hiện và app '
                        'tự kéo về. Ngoài giờ làm bài máy dùng bình '
                        'thường. Nếu màn che kẹt, phụ huynh nhấn giữ '
                        'màn che 5 giây để gỡ tạm thời.'
                    : 'Cần cấp một lần 2 quyền dưới đây (không dùng '
                        'Trợ năng nên app ngân hàng không kêu). Cấp '
                        'xong quay lại đây bấm «Kiểm tra lại».',
            style: _bodyStyle,
          ),
          if (status != null) ...[
            _permissionRow(
              label: 'Vẽ trên ứng dụng khác',
              granted: status.overlayPermission,
              onOpenSettings: FocusLockService.openOverlaySettings,
            ),
            _permissionRow(
              label: 'Truy cập dữ liệu sử dụng',
              granted: status.usageAccess,
              onOpenSettings: FocusLockService.openUsageAccessSettings,
            ),
            const SizedBox(height: 10),
            Text(_statusLines(status), style: _bodyStyle),
            if (status.lockLog.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text('Nhật ký khóa gần nhất:',
                  style: TextStyle(
                      fontSize: 15, fontWeight: FontWeight.bold)),
              const SizedBox(height: 4),
              SelectableText(status.lockLog,
                  style: const TextStyle(
                      fontSize: 13, fontFamily: 'monospace')),
              const SizedBox(height: 8),
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: () async {
                    await Clipboard.setData(
                        ClipboardData(text: status.lockLog));
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('Đã sao chép nhật ký khóa')),
                      );
                    }
                  },
                  child: const Text('Sao chép nhật ký',
                      style: TextStyle(fontSize: 16)),
                ),
              ),
            ],
          ],
          const SizedBox(height: 12),
          SizedBox(
            height: 52,
            width: double.infinity,
            child: OutlinedButton(
              onPressed: _refresh,
              child:
                  const Text('Kiểm tra lại', style: TextStyle(fontSize: 17)),
            ),
          ),
        ],
      ),
    );
  }
}
