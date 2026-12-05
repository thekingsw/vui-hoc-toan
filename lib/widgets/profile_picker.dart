import 'package:flutter/material.dart';

import '../services/profile_logic.dart';
import '../theme/game_theme.dart';

/// Bộ chọn bé để xem thống kê trong góc phụ huynh: chạm vào bé
/// để xem số liệu của bé đó. KHÔNG đổi hồ sơ đang chơi của app —
/// bé đang chơi được ghi chú «(đang chơi)» bên cạnh tên.
class ProfilePicker extends StatelessWidget {
  const ProfilePicker({
    super.key,
    required this.profiles,
    required this.activeId,
    required this.viewId,
    required this.onPick,
  });

  final List<ChildProfile> profiles;
  final int activeId;
  final int viewId;
  final ValueChanged<int> onPick;

  @override
  Widget build(BuildContext context) {
    if (profiles.isEmpty) return const SizedBox.shrink();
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
              Icon(Icons.bar_chart, color: GameColors.seaDeep, size: 24),
              SizedBox(width: 8),
              Expanded(
                child: Text('Xem thống kê của bé',
                    style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: GameColors.ink)),
              ),
            ],
          ),
          const SizedBox(height: 4),
          const Text(
            'Chọn bé để xem số liệu bên dưới. Bé đang chơi trong app không thay đổi.',
            style: TextStyle(fontSize: 14, color: GameColors.ink),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final profile in profiles)
                ChoiceChip(
                  avatar: Icon(
                    profile.isGirl ? Icons.face_3 : Icons.face,
                    size: 22,
                    color: profile.id == viewId
                        ? Colors.white
                        : GameColors.seaDeep,
                  ),
                  label: Text(
                    profile.id == activeId
                        ? '${profile.name} (đang chơi)'
                        : profile.name,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w700),
                  ),
                  selected: profile.id == viewId,
                  selectedColor: GameColors.seaDeep,
                  labelStyle: TextStyle(
                    color:
                        profile.id == viewId ? Colors.white : GameColors.ink,
                  ),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  onSelected: (_) => onPick(profile.id),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
