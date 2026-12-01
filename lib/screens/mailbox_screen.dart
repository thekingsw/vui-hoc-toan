import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/haptic_service.dart';
import '../services/profile_logic.dart';
import '../theme/game_theme.dart';
import '../widgets/letter_dialog.dart';
import '../game/mascot/mascot_controller.dart';
import '../game/mascot/outfit_mascot.dart' show outfitsProvider;
import '../game/mascot/outfits.dart' show outfitsForGender;

/// Mở một lá thư: lần đầu thì ghi opened + nhận xu + âm bottle,
/// đọc lại thì chỉ hiện tờ thư. Dùng chung cho bản đồ và Hộp thư.
Future<void> openLetter(
  BuildContext context,
  WidgetRef ref,
  Map<String, Object?> row,
) async {
  final db = ref.read(databaseProvider);
  final id = row['id'] as String;
  final wasUnopened = row['opened_at'] == null;
  var coins = 0;
  if (wasUnopened) {
    coins = await db.openBottleMessage(id);
    ref.read(soundServiceProvider).playBottle();
    ref.read(hapticServiceProvider).fire(HapticEvent.combo);
    // Mở thư của ba: linh vật vui nhảy (F9 mục 3.3).
    fireMascotReaction(ref, MascotState.happyHop);
    ref.read(progressRefreshProvider.notifier).state++;
  }
  if (!context.mounted) return;
  // F7 mục 7C gắn F3: bé có ước mơ đang chọn thì thư hiện dòng góp xu.
  String? wishLine;
  if (coins > 0) {
    final wishId = await db.wishItemId();
    if (wishId != null) {
      final items = await ref.read(shopItemsProvider.future);
      final outfits = await ref.read(outfitsProvider.future);
      // Đợt 4 bước 3: chỉ góp xu cho món ước mơ hợp giới tính hồ sơ
      // (món không còn hiện ở cửa hàng thì thư không nhắc tên nữa).
      final profile = await ref.read(activeProfileProvider.future);
      final visible =
          outfitsForGender(outfits, profile?.gender ?? genderBoy);
      String? wishName;
      for (final i in items) {
        if (i.id == wishId) wishName = i.name;
      }
      for (final o in visible) {
        if (o.ownedId == wishId) wishName = o.name;
      }
      if (wishName != null) {
        wishLine = 'Ba góp cho con $coins xu để mua $wishName!';
      }
    }
  }
  if (!context.mounted) return;
  final received = DateTime.fromMillisecondsSinceEpoch(
      (row['received_at'] as int?) ?? 0);
  await showDialog<void>(
    context: context,
    builder: (ctx) => LetterDialog(
      text: row['text'] as String,
      dateLabel: _fmtDate(received),
      coins: coins,
      wishLine: wishLine,
      onClose: () => Navigator.of(ctx).pop(),
    ),
  );
}

String _fmtDate(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';

/// Hộp thư (DESIGN F3.5): danh sách thư, hàng 72dp, chấm cam thư
/// chưa mở, chạm mở lại tờ thư.
class MailboxScreen extends ConsumerWidget {
  const MailboxScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final letters = ref.watch(bottleMessagesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hộp thư',
            style: TextStyle(fontFamily: 'Baloo2', fontWeight: FontWeight.w700)),
        backgroundColor: GameColors.seaDeep,
        foregroundColor: Colors.white,
      ),
      body: letters.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('Chưa đọc được hộp thư.')),
        data: (rows) {
          if (rows.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'Hộp thư trống. Khi ba gửi thư, chai thư sẽ trôi vào bờ!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontFamily: 'Nunito', fontSize: 16),
                ),
              ),
            );
          }
          return ListView.separated(
            itemCount: rows.length,
            separatorBuilder: (_, __) => const Divider(height: 1),
            itemBuilder: (context, i) {
              final row = rows[i];
              final text = row['text'] as String;
              final preview =
                  text.length > 40 ? '${text.substring(0, 40)}…' : text;
              final unopened = row['opened_at'] == null;
              final received = DateTime.fromMillisecondsSinceEpoch(
                  (row['received_at'] as int?) ?? 0);
              return SizedBox(
                height: 72,
                child: ListTile(
                  leading: Stack(
                    children: [
                      Icon(
                        unopened ? Icons.mail : Icons.drafts,
                        size: 32,
                        color: GameColors.seaDeep,
                      ),
                      if (unopened)
                        Positioned(
                          right: 0,
                          top: 0,
                          child: Container(
                            width: 10,
                            height: 10,
                            decoration: const BoxDecoration(
                              color: GameColors.accent,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                  title: Text(
                    preview,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: 'Nunito',
                      fontWeight: unopened ? FontWeight.w800 : FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                  subtitle: Text(_fmtDate(received),
                      style: const TextStyle(
                          fontFamily: 'Nunito', color: GameColors.mystery)),
                  onTap: () => openLetter(context, ref, row),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
