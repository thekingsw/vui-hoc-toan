import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/avatar_logic.dart';
import '../services/profile_logic.dart';
import '../theme/game_theme.dart';
import '../widgets/mascot.dart';
import '../widgets/profile_avatar.dart';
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

  @override
  Widget build(BuildContext context) {
    final avatarDefs = ref.watch(avatarDefsProvider).valueOrNull ?? const [];
    final chosenIds =
        ref.watch(profileAvatarIdsProvider).valueOrNull ?? const {};

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E1),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
          children: [
            const Center(
              child: MascotWidget(mood: MascotMood.excited, size: 96),
            ),
            const SizedBox(height: 16),
            const Text(
              'Ai đang học nào?',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Baloo2',
                fontSize: 32,
                fontWeight: FontWeight.w800,
                color: GameColors.ink,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Chạm vào thẻ của con để bắt đầu nhé!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontFamily: 'Nunito',
                fontSize: 16,
                color: GameColors.ink,
              ),
            ),
            const SizedBox(height: 24),
            for (final profile in widget.profiles) ...[
              _ProfileChoiceCard(
                profile: profile,
                avatarAsset: _avatarAssetFor(profile, avatarDefs, chosenIds),
                isLastUsed: profile.id == widget.lastUsedProfileId,
                selecting: _selectingId == profile.id,
                enabled: _selectingId == null,
                onTap: () => _select(profile),
              ),
              const SizedBox(height: 16),
            ],
          ],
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
    final color = profileColor(profile.id);
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(24),
      child: InkWell(
        key: ValueKey('profile-choice-${profile.id}'),
        borderRadius: BorderRadius.circular(24),
        onTap: enabled ? onTap : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 112),
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: color, width: 3),
            boxShadow: [
              BoxShadow(
                color: GameColors.seaDeep.withOpacity(0.14),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              if (avatarAsset != null)
                ProfileAvatar(
                  assetPath: avatarAsset!,
                  color: color,
                  size: 72,
                )
              else
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: profile.isGirl
                        ? const Color(0xFFF8BBD0)
                        : const Color(0xFFBBDEFB),
                    shape: BoxShape.circle,
                    border: Border.all(color: color, width: 3),
                  ),
                  child: Icon(
                    profile.isGirl ? Icons.face_3 : Icons.face,
                    color: GameColors.ink,
                    size: 44,
                  ),
                ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      profile.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: GameColors.ink,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Lớp ${profile.grade} · ${profile.isGirl ? 'Bé gái' : 'Bé trai'}',
                      style: const TextStyle(
                        fontFamily: 'Nunito',
                        fontSize: 16,
                        color: GameColors.ink,
                      ),
                    ),
                    if (isLastUsed) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: GameColors.sand,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Lần trước',
                          style: TextStyle(
                            fontFamily: 'Nunito',
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: GameColors.ink,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (selecting)
                const SizedBox(
                  width: 28,
                  height: 28,
                  child: CircularProgressIndicator(strokeWidth: 3),
                )
              else
                Icon(Icons.chevron_right, color: color, size: 32),
            ],
          ),
        ),
      ),
    );
  }
}
