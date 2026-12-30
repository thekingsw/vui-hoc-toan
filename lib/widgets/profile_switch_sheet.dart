import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/avatar_logic.dart';
import '../services/profile_logic.dart';
import 'pin_dialog.dart';
import '../theme/game_theme.dart';
import 'profile_avatar.dart';

/// Danh sách chọn bé đang chơi (Đợt 4). Widget thuần (nhận tham số)
/// để test tràn được; [ProfileSwitchSheet] nối dữ liệu thật.
///
/// Mỗi dòng hiện avatar tròn viền màu riêng của bé đó (Đợt 4 —
/// avatar hồ sơ); chưa nạp được danh mục avatar thì hiện biểu
/// tượng mặt như trước.
class ProfilePickerList extends StatelessWidget {
  const ProfilePickerList({
    super.key,
    required this.profiles,
    required this.activeId,
    required this.onSelect,
    this.avatarDefs = const [],
    this.chosenAvatarIds = const {},
  });

  final List<ChildProfile> profiles;
  final int activeId;
  final void Function(ChildProfile profile) onSelect;

  /// Danh mục avatar (trống = chưa nạp xong, dùng biểu tượng cũ).
  final List<AvatarDef> avatarDefs;

  /// Avatar đã chọn của từng hồ sơ (profile_id -> avatar_id).
  final Map<int, String?> chosenAvatarIds;

  /// Ảnh avatar của [profile]: lựa chọn đã lưu (tin tưởng vì chỉ
  /// chọn được avatar đã sở hữu, reset tiến độ đã xóa lựa chọn),
  /// chưa chọn thì mặc định theo giới tính.
  String? _avatarAssetFor(ChildProfile profile) {
    if (avatarDefs.isEmpty) return null;
    final id = resolveAvatarId(
      avatarDefs,
      gender: profile.gender,
      chosenId: chosenAvatarIds[profile.id],
      ownedIds: {for (final d in avatarDefs) d.ownedId},
    );
    return avatarById(avatarDefs, id)?.asset;
  }

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      itemCount: profiles.length,
      separatorBuilder: (_, __) => const SizedBox(height: 10),
      itemBuilder: (context, i) {
        final profile = profiles[i];
        final active = profile.id == activeId;
        return Material(
          color: active ? GameColors.sand : GameColors.fog,
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: () => onSelect(profile),
            child: Container(
              constraints: const BoxConstraints(minHeight: 64),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: active ? GameColors.accent : GameColors.mystery,
                  width: active ? 2.5 : 1.5,
                ),
              ),
              child: Row(
                children: [
                  if (_avatarAssetFor(profile) != null)
                    ProfileAvatar(
                      assetPath: _avatarAssetFor(profile)!,
                      color: profileColor(profile.id),
                      size: 44,
                    )
                  else
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: profile.isGirl
                            ? const Color(0xFFF8BBD0)
                            : const Color(0xFFBBDEFB),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        profile.isGirl ? Icons.face_3 : Icons.face,
                        color: GameColors.ink,
                        size: 28,
                      ),
                    ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          profile.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'Baloo2',
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: GameColors.ink,
                          ),
                        ),
                        Text(
                          'Lớp ${profile.grade} · ${profile.isGirl ? 'Bé gái' : 'Bé trai'}',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: GameColors.ink.withOpacity(0.72),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (active)
                    const Icon(Icons.check_circle,
                        color: GameColors.correct, size: 28),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Sheet «Đổi bé» mở từ menu «Thêm»: chạm một bé để đổi hồ sơ đang
/// chơi; mọi số liệu trên HUD/bản đồ đổi theo bé đó.
class ProfileSwitchSheet extends ConsumerWidget {
  const ProfileSwitchSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profilesAsync = ref.watch(profilesProvider);
    final activeId = ref.watch(activeProfileIdProvider);
    final avatarDefs = ref.watch(avatarDefsProvider).valueOrNull ?? const [];
    final chosenAvatarIds =
        ref.watch(profileAvatarIdsProvider).valueOrNull ?? const {};
    final maxHeight = MediaQuery.of(context).size.height * 0.6;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 44,
                  height: 5,
                  decoration: BoxDecoration(
                    color: GameColors.mystery,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Đổi bé',
                style: TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: GameColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: profilesAsync.when(
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Text('Lỗi hồ sơ: $e'),
                  data: (profiles) => ProfilePickerList(
                    profiles: profiles,
                    activeId: activeId,
                    avatarDefs: avatarDefs,
                    chosenAvatarIds: chosenAvatarIds,
                    onSelect: (profile) async {
                      if (profile.id == activeId) {
                        Navigator.of(context).pop();
                        return;
                      }
                      // Đổi sang hồ sơ bé khác phải nhập PIN của
                      // bé đó (mặc định 1111) hoặc PIN phụ huynh,
                      // tránh các bé vào hồ sơ của nhau.
                      final pin = await askPinDialog(
                        context,
                        title: 'PIN của ${profile.name}',
                        hint: 'Nhập PIN 4 số của ${profile.name} '
                            '(chưa đổi thì là 1111), hoặc PIN phụ huynh.',
                      );
                      if (pin == null || !context.mounted) return;
                      final db = ref.read(databaseProvider);
                      final ok = await db.verifyChildPin(profile.id, pin) ||
                          await db.verifyPin(pin);
                      if (!context.mounted) return;
                      if (!ok) {
                        ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('PIN chưa đúng.')));
                        return;
                      }
                      Navigator.of(context).pop();
                      await switchProfile(ref, profile.id);
                    },
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
