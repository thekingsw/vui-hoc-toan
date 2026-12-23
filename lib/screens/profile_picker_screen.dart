import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/avatar_logic.dart';
import '../services/profile_logic.dart';
import '../theme/game_theme.dart';
import '../widgets/profile_avatar.dart';
import 'create_profile_screen.dart';
import 'home_screen.dart';

/// Màn «Ai đang học nào?» hiện ngay lúc vào app khi có từ 2 hồ sơ.
///
/// Bấm thẻ của bé nào thì [switchProfile] đặt đúng hồ sơ đó
/// (DB + provider + settings), chốt chuỗi/nhiệm vụ hôm nay cho bé
/// đó, làm mới tiến độ rồi mới vào Home — popup Tip ở Home vì thế
/// hiện theo đúng lớp/kỹ năng của bé vừa chọn.
class ProfilePickerScreen extends ConsumerStatefulWidget {
  const ProfilePickerScreen({
    super.key,
    required this.profiles,
    required this.lastUsedProfileId,
    this.onSelected,
  });

  final List<ChildProfile> profiles;

  /// Hồ sơ dùng lần trước (chỉ để đánh dấu «Lần trước» trên thẻ).
  final int lastUsedProfileId;

  /// Việc làm sau khi chọn xong. Null = vào Home như luồng thật;
  /// test tiêm callback để kiểm chứng không cần dựng cả Home.
  final VoidCallback? onSelected;

  @override
  ConsumerState<ProfilePickerScreen> createState() =>
      _ProfilePickerScreenState();
}

class _ProfilePickerScreenState extends ConsumerState<ProfilePickerScreen> {
  int? _selectingId;
  late List<ChildProfile> _profiles = widget.profiles;

  String? _avatarAssetFor(
    ChildProfile profile,
    List<AvatarDef> defs,
    Map<int, String?> chosenIds,
  ) {
    if (defs.isEmpty) return null;
    final id = resolveAvatarId(
      defs,
      gender: profile.gender,
      chosenId: chosenIds[profile.id],
      // Avatar đã chọn chỉ chọn được khi đã sở hữu; ở màn chọn bé
      // tin tưởng lựa chọn đã lưu như bảng «Đổi bé» hiện tại.
      ownedIds: {for (final d in defs) d.ownedId},
    );
    return avatarById(defs, id)?.asset;
  }

  Future<void> _select(ChildProfile profile) async {
    if (_selectingId != null) return;
    setState(() => _selectingId = profile.id);
    ref.read(soundServiceProvider).playTap();
    await switchProfile(ref, profile.id);
    if (!mounted) return;
    if (widget.onSelected != null) {
      widget.onSelected!();
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const HomeScreen()),
    );
  }

  Future<void> _addAccount() async {
    await Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const CreateProfileScreen()),
    );
    if (!mounted) return;
    ref.invalidate(profilesProvider);
    final fresh = await ref.read(profilesProvider.future);
    if (!mounted) return;
    setState(() => _profiles = fresh);
  }

  @override
  Widget build(BuildContext context) {
    final avatarDefs = ref.watch(avatarDefsProvider).valueOrNull ?? const [];
    final chosenIds =
        ref.watch(profileAvatarIdsProvider).valueOrNull ?? const {};

    return Scaffold(
      backgroundColor: const Color(0xFFFFF3D6),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: IntrinsicHeight(
                child: Column(
                children: [
            // Phần trên cắt từ chính ảnh mẫu anh gửi 23/12: cáo trên
            // mây + tiêu đề + dòng phụ. Thẻ bên dưới là code thật để
            // bấm chọn đúng bé, tên/lớp/avatar theo hồ sơ.
            Image.asset(
              'assets/images/profile_header.webp',
              width: double.infinity,
              fit: BoxFit.fitWidth,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 8),
              child: Column(
                children: [
                  for (final profile in _profiles) ...[
                    _ProfileChoiceCard(
                      profile: profile,
                      avatarAsset:
                          _avatarAssetFor(profile, avatarDefs, chosenIds),
                      isLastUsed: profile.id == widget.lastUsedProfileId,
                      selecting: _selectingId == profile.id,
                      enabled: _selectingId == null,
                      onTap: () => _select(profile),
                    ),
                    const SizedBox(height: 18),
                  ],
                  const SizedBox(height: 6),
                  Center(
                    child: InkWell(
                      key: const ValueKey('profile-add-account'),
                      borderRadius: BorderRadius.circular(18),
                      onTap: _selectingId == null ? _addAccount : null,
                      child: Image.asset(
                        'assets/images/profile_add_btn.webp',
                        width: 240,
                        fit: BoxFit.fitWidth,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            Image.asset(
              'assets/images/profile_bottom.webp',
              width: double.infinity,
              fit: BoxFit.fitWidth,
            ),
                ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ProfileChoiceCard extends StatelessWidget {
  const _ProfileChoiceCard({
    required this.profile,
    required this.avatarAsset,
    required this.isLastUsed,
    required this.selecting,
    required this.enabled,
    required this.onTap,
  });

  final ChildProfile profile;
  final String? avatarAsset;
  final bool isLastUsed;
  final bool selecting;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    // Khung thẻ là ảnh tạo riêng để trống ruột (anh chốt 23/12: làm
    // bằng tạo ảnh rồi ghép code), avatar/tên/lớp ghép đè lên.
    final color =
        profile.isGirl ? const Color(0xFF43A047) : const Color(0xFF2196D3);
    return InkWell(
      key: ValueKey('profile-choice-${profile.id}'),
      borderRadius: BorderRadius.circular(28),
      onTap: enabled ? onTap : null,
      child: AspectRatio(
        aspectRatio: 2.95,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Image.asset(
              profile.isGirl
                  ? 'assets/images/profile_card_girl.webp'
                  : 'assets/images/profile_card_boy.webp',
              fit: BoxFit.fill,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 8),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      if (avatarAsset != null)
                        ProfileAvatar(
                          assetPath: avatarAsset!,
                          color: color,
                          size: 76,
                        )
                      else
                        Container(
                          width: 76,
                          height: 76,
                          decoration: BoxDecoration(
                            color: profile.isGirl
                                ? const Color(0xFFF8BBD0)
                                : const Color(0xFFBBDEFB),
                            shape: BoxShape.circle,
                            border: Border.all(color: color, width: 4),
                          ),
                          child: Icon(
                            profile.isGirl ? Icons.face_3 : Icons.face,
                            color: GameColors.ink,
                            size: 48,
                          ),
                        ),
                      Positioned(
                        right: -4,
                        bottom: -4,
                        child: Icon(
                          profile.isGirl ? Icons.local_florist : Icons.star,
                          color: profile.isGirl
                              ? const Color(0xFFFFB74D)
                              : const Color(0xFFFFC107),
                          size: 28,
                          shadows: const [
                            Shadow(color: Colors.white, blurRadius: 4),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Baloo2',
                            fontSize: 28,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF1D3A4D),
                          ),
                        ),
                        Text(
                          'Lớp ${profile.grade} · ${profile.isGirl ? 'Bé gái' : 'Bé trai'}',
                          style: const TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF33566B),
                          ),
                        ),
                        if (isLastUsed) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFE3A3),
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(
                                  color: const Color(0xFFF2B84B), width: 1.5),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.schedule,
                                    size: 16, color: Color(0xFF8A5A00)),
                                SizedBox(width: 5),
                                Flexible(
                                  child: Text(
                                    'Lần trước',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontFamily: 'Nunito',
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF8A5A00),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (selecting)
                    const SizedBox(
                      width: 48,
                      height: 48,
                      child: Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(strokeWidth: 3),
                      ),
                    )
                  else
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: color,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: color.withOpacity(0.4),
                            blurRadius: 8,
                            offset: const Offset(0, 3),
                          ),
                        ],
                      ),
                      child: const Icon(Icons.chevron_right,
                          color: Colors.white, size: 32),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
