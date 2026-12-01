import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../screens/collection_screen.dart';
import '../screens/exam_screen.dart';
import '../screens/mailbox_screen.dart';
import '../screens/my_island_screen.dart';
import '../screens/parent_screen.dart';
import '../theme/game_theme.dart';
import 'profile_switch_sheet.dart';

/// Một mục trong menu «Thêm» (F0 §2.3): thêm tính năng = thêm một
/// dòng vào [kMoreItems], không thêm vào HUD/dock.
class MoreItem {
  const MoreItem({
    required this.id,
    required this.icon,
    required this.label,
    this.hasDot,
    this.holdToOpen = false,
    required this.onTap,
  });

  final String id;
  final IconData icon;
  final String label;
  final bool Function(WidgetRef ref)? hasDot;

  /// Giữ 2 giây mới mở (mục Phụ huynh).
  final bool holdToOpen;
  final void Function(BuildContext context, WidgetRef ref) onTap;
}

final kMoreItems = <MoreItem>[
  MoreItem(
    id: 'exam',
    icon: Icons.assignment_outlined,
    label: 'Thi thử',
    onTap: (context, ref) {
      Navigator.of(context).pop();
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ExamScreen()),
      );
    },
  ),
  MoreItem(
    id: 'collection',
    icon: Icons.emoji_events_outlined,
    label: 'Bộ sưu tập',
    hasDot: (ref) => (ref.watch(unseenBadgeProvider).value ?? 0) > 0,
    onTap: (context, ref) {
      Navigator.of(context).pop();
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const CollectionScreen()),
      );
    },
  ),
  MoreItem(
    id: 'mailbox',
    icon: Icons.mail_outline,
    label: 'Hộp thư',
    hasDot: (ref) => (ref.watch(unopenedBottleProvider).value ?? 0) > 0,
    onTap: (context, ref) {
      Navigator.of(context).pop();
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const MailboxScreen()),
      );
    },
  ),
  MoreItem(
    id: 'my_island',
    icon: Icons.terrain,
    label: 'Đảo của tớ',
    onTap: (context, ref) {
      Navigator.of(context).pop();
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const MyIslandScreen()),
      );
    },
  ),
  MoreItem(
    id: 'switch_profile',
    icon: Icons.switch_account_outlined,
    label: 'Đổi bé',
    onTap: (context, ref) {
      Navigator.of(context).pop();
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        builder: (_) => const ProfileSwitchSheet(),
      );
    },
  ),
  MoreItem(
    id: 'sound',
    icon: Icons.volume_up,
    label: 'Âm thanh',
    onTap: (context, ref) async {
      final db = ref.read(databaseProvider);
      final next = !ref.read(soundOnProvider);
      ref.read(soundOnProvider.notifier).state = next;
      ref.read(soundServiceProvider).enabled = next;
      if (next) ref.read(soundServiceProvider).startWaves();
      await db.setSoundOn(next);
    },
  ),
  MoreItem(
    id: 'parent',
    icon: Icons.family_restroom,
    label: 'Phụ huynh',
    holdToOpen: true,
    onTap: (context, ref) {
      Navigator.of(context).pop();
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const ParentScreen()),
      );
    },
  ),
];

/// Menu «Thêm»: lưới 3 cột cuộn được, cao tối đa 60% màn hình.
class MoreMenuSheet extends ConsumerWidget {
  const MoreMenuSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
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
                'Thêm',
                style: TextStyle(
                  fontFamily: 'Baloo2',
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: GameColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              Flexible(
                child: GridView.builder(
                  shrinkWrap: true,
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisExtent: 88,
                    crossAxisSpacing: 10,
                    mainAxisSpacing: 10,
                  ),
                  itemCount: kMoreItems.length,
                  itemBuilder: (context, i) => _MoreTile(item: kMoreItems[i]),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MoreTile extends ConsumerStatefulWidget {
  const _MoreTile({required this.item});

  final MoreItem item;

  @override
  ConsumerState<_MoreTile> createState() => _MoreTileState();
}

class _MoreTileState extends ConsumerState<_MoreTile>
    with SingleTickerProviderStateMixin {
  AnimationController? _hold;
  Timer? _holdTimer;

  @override
  void dispose() {
    _hold?.dispose();
    _holdTimer?.cancel();
    super.dispose();
  }

  IconData get _icon {
    if (widget.item.id == 'sound') {
      return ref.watch(soundOnProvider)
          ? Icons.volume_up
          : Icons.volume_off;
    }
    return widget.item.icon;
  }

  void _startHold() {
    _hold ??= AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    );
    _hold!.forward(from: 0);
    _holdTimer = Timer(const Duration(seconds: 2), () {
      if (mounted) widget.item.onTap(context, ref);
    });
  }

  void _cancelHold({required bool showHint}) {
    final wasHolding = _holdTimer?.isActive ?? false;
    _holdTimer?.cancel();
    _hold?.reset();
    if (showHint && wasHolding) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Giữ nút 2 giây để mở Góc phụ huynh'),
          duration: Duration(seconds: 2),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasDot = widget.item.hasDot?.call(ref) ?? false;
    final tile = Container(
      decoration: BoxDecoration(
        color: GameColors.fog,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: GameColors.mystery, width: 1.5),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              if (widget.item.holdToOpen && _hold != null)
                SizedBox(
                  width: 48,
                  height: 48,
                  child: AnimatedBuilder(
                    animation: _hold!,
                    builder: (_, __) => CircularProgressIndicator(
                      value: _hold!.value,
                      strokeWidth: 3,
                      color: GameColors.seaDeep,
                    ),
                  ),
                ),
              Icon(_icon, size: 32, color: GameColors.seaDeep),
              if (hasDot)
                Positioned(
                  right: 0,
                  top: 0,
                  child: Container(
                    width: 9,
                    height: 9,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text(
              widget.item.label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: GameColors.ink,
              ),
            ),
          ),
        ],
      ),
    );
    if (widget.item.holdToOpen) {
      return GestureDetector(
        onTapDown: (_) => _startHold(),
        onTapUp: (_) => _cancelHold(showHint: true),
        onTapCancel: () => _cancelHold(showHint: false),
        child: tile,
      );
    }
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: () => widget.item.onTap(context, ref),
      child: tile,
    );
  }
}
