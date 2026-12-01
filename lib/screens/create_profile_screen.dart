import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../theme/game_theme.dart';
import '../widgets/mascot.dart';
import '../widgets/profile_form.dart';
import 'home_screen.dart';

/// Màn tạo hồ sơ bé (Đợt 4):
/// - [isFirst] = true: lần đầu mở app chưa có hồ sơ nào — tạo xong
///   vào thẳng bản đồ.
/// - [isFirst] = false: tạo thêm từ Góc phụ huynh — tạo xong quay lại.
class CreateProfileScreen extends ConsumerWidget {
  const CreateProfileScreen({super.key, this.isFirst = false});

  final bool isFirst;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: const Color(0xFFFFF8E1),
      appBar: isFirst
          ? null
          : AppBar(title: const Text('Thêm hồ sơ bé')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (isFirst) ...[
                const Row(
                  children: [
                    MascotWidget(mood: MascotMood.excited, size: 72),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Chào bé đến với Đảo toán học!',
                            style: TextStyle(
                              fontFamily: 'Baloo2',
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: GameColors.ink,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Cho mình biết tên của bé nhé.',
                            style:
                                TextStyle(fontSize: 15, color: Colors.brown),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
              ],
              Expanded(
                child: ProfileForm(
                  submitLabel: isFirst ? 'Bắt đầu nào!' : 'Tạo hồ sơ',
                  onSubmit: (name, grade, gender) async {
                    final db = ref.read(databaseProvider);
                    final id = await db.createProfile(
                      name: name,
                      grade: grade,
                      gender: gender,
                    );
                    await switchProfile(ref, id);
                    if (!context.mounted) return;
                    if (isFirst) {
                      Navigator.of(context).pushReplacement(
                        MaterialPageRoute(
                            builder: (_) => const HomeScreen()),
                      );
                    } else {
                      Navigator.of(context).pop();
                    }
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
