import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../game/mascot/mascot_controller.dart';
import '../game/mascot/outfit_mascot.dart';
import '../game/mascot/outfits.dart';
import '../game/shop/loadout.dart';
import '../game/shop/shop_items.dart';
import '../game/shop/shop_stage.dart';
import '../providers/app_providers.dart';

/// Màn «Thử hoạt cảnh» (F9 mục 4): phụ huynh duyệt mọi trạng thái
/// linh vật trong một phút — chọn trang phục/thuyền/cờ, bấm từng
/// trạng thái, bật/tắt giảm hiệu ứng. Cảnh là chính `ShopStage`.
class EmoteTestScreen extends ConsumerStatefulWidget {
  const EmoteTestScreen({super.key});

  @override
  ConsumerState<EmoteTestScreen> createState() => _EmoteTestScreenState();
}

class _EmoteTestScreenState extends ConsumerState<EmoteTestScreen> {
  final _controller = MascotController();
  Loadout _preview = const Loadout(outfit: noneOutfit);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final outfits = ref.watch(outfitsProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <Outfit>[],
        );
    final items = ref.watch(shopItemsProvider).maybeWhen(
          data: (l) => l,
          orElse: () => const <ShopItem>[],
        );
    final boats = items.where((i) => i.slot == 'boat').toList();
    final flags = items.where((i) => i.slot == 'flag').toList();
    final defaultBoat = boats.firstWhere(
      (b) => b.id == 'boat_wood',
      orElse: () => boats.isEmpty
          ? const ShopItem(
              id: 'boat_wood',
              name: 'Thuyền gỗ',
              slot: 'boat',
              price: 0,
              asset: 'assets/images/items/boat_wood.webp',
              anchorX: 0.5,
              anchorY: 0.5,
              anchorScale: 1,
            )
          : boats.first,
    );

    return Scaffold(
      appBar: AppBar(title: const Text('Thử hoạt cảnh')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SizedBox(
            height: 260,
            child: ShopStage(
              preview: _preview,
              controller: _controller,
              defaultBoat: defaultBoat,
            ),
          ),
          const SizedBox(height: 12),
          _selector<Outfit>(
            label: 'Trang phục',
            value: _preview.outfit,
            options: [noneOutfit, ...outfits],
            nameOf: (o) => o.name,
            onChanged: (o) => setState(() => _preview = _preview.withOutfit(o)),
          ),
          _selector<ShopItem?>(
            label: 'Thuyền',
            value: _preview.boat,
            options: [null, ...boats],
            nameOf: (b) => b?.name ?? 'Thuyền gỗ (mặc định)',
            onChanged: (b) => setState(() => _preview = Loadout(
                outfit: _preview.outfit, boat: b, flag: _preview.flag)),
          ),
          _selector<ShopItem?>(
            label: 'Cờ',
            value: _preview.flag,
            options: [null, ...flags],
            nameOf: (f) => f?.name ?? 'Cờ mặc định',
            onChanged: (f) => setState(() => _preview = Loadout(
                outfit: _preview.outfit, boat: _preview.boat, flag: f)),
          ),
          SwitchListTile(
            title: const Text('Giảm hiệu ứng'),
            value: ref.watch(reduceEffectsProvider),
            onChanged: (v) async {
              ref.read(reduceEffectsProvider.notifier).state = v;
              await ref.read(databaseProvider).setReduceEffects(v);
            },
          ),
          const SizedBox(height: 8),
          const Text('Trạng thái',
              style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final s in MascotState.values)
                FilledButton.tonal(
                  onPressed: () => _play(s),
                  child: Text(s.name),
                ),
            ],
          ),
        ],
      ),
    );
  }

  void _play(MascotState s) {
    if (s == MascotState.tryOn || s == MascotState.bought) {
      _controller.play(s, outfit: _preview.outfit);
    } else if (s == MascotState.cantAfford) {
      _controller.play(s, bubbleText: 'Cần thêm 50 xu nhé!');
    } else {
      _controller.play(s);
    }
  }

  Widget _selector<T>({
    required String label,
    required T value,
    required List<T> options,
    required String Function(T) nameOf,
    required ValueChanged<T> onChanged,
  }) {
    return Row(
      children: [
        SizedBox(
            width: 110,
            child: Text(label,
                style: const TextStyle(fontWeight: FontWeight.w600))),
        Expanded(
          child: DropdownButton<T>(
            value: value,
            isExpanded: true,
            items: [
              for (final o in options)
                DropdownMenuItem(value: o, child: Text(nameOf(o))),
            ],
            onChanged: (v) {
              if (v != null || null is T) onChanged(v as T);
            },
          ),
        ),
      ],
    );
  }
}
