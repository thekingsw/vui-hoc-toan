import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/app_providers.dart';
import '../services/sound_service.dart';
import '../theme/game_theme.dart';

/// Màn «Thử âm thanh» (DESIGN F1.4) — phụ huynh nghe trước cả bộ âm
/// thanh: từng file, chuỗi đúng 1→6, mô phỏng combo 7, và chỉnh âm
/// lượng nhạc nền.
class SoundTestScreen extends ConsumerStatefulWidget {
  const SoundTestScreen({super.key});

  @override
  ConsumerState<SoundTestScreen> createState() => _SoundTestScreenState();
}

class _SoundTestScreenState extends ConsumerState<SoundTestScreen> {
  Timer? _seqTimer;
  bool _playingSeq = false;

  @override
  void dispose() {
    _seqTimer?.cancel();
    super.dispose();
  }

  void _playChain() {
    final sound = ref.read(soundServiceProvider);
    _seqTimer?.cancel();
    setState(() => _playingSeq = true);
    var n = 0;
    sound.playCorrect(combo: 1);
    _seqTimer = Timer.periodic(const Duration(milliseconds: 450), (t) {
      n++;
      if (n >= 6) {
        t.cancel();
        if (mounted) setState(() => _playingSeq = false);
        return;
      }
      sound.playCorrect(combo: n + 1);
    });
  }

  void _playComboSim() {
    final sound = ref.read(soundServiceProvider);
    _seqTimer?.cancel();
    setState(() => _playingSeq = true);
    var n = 0;
    void step() {
      n++;
      sound.playCorrect(combo: n);
      if (n == 3 || n == 5 || n == 7) {
        Timer(const Duration(milliseconds: 120), sound.playCombo);
      }
      if (n >= 7) {
        if (mounted) setState(() => _playingSeq = false);
        return;
      }
      _seqTimer = Timer(const Duration(milliseconds: 550), step);
    }

    step();
  }

  @override
  Widget build(BuildContext context) {
    final sound = ref.read(soundServiceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Thử âm thanh')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Nghe thử bộ âm thanh «Đảo nhạc cụ». Tiếng đúng đi lên theo '
            'thang 6 bậc, tiếng sai trượt xuống mềm.',
            style: TextStyle(fontSize: 15, color: GameColors.ink),
          ),
          const SizedBox(height: 16),
          Wrap(
            spacing: 12,
            runSpacing: 12,
            children: [
              FilledButton.icon(
                onPressed: _playingSeq ? null : _playChain,
                icon: const Icon(Icons.trending_up),
                label: const Text('Chuỗi đúng 1→6'),
              ),
              FilledButton.icon(
                onPressed: _playingSeq ? null : _playComboSim,
                icon: const Icon(Icons.local_fire_department),
                label: const Text('Mô phỏng combo 7'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('Âm lượng nhạc nền',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          Slider(
            value: sound.musicBaseVolume,
            min: 0,
            max: 0.4,
            divisions: 40,
            label: sound.musicBaseVolume.toStringAsFixed(2),
            onChanged: (v) => setState(() => sound.musicBaseVolume = v),
          ),
          const Divider(),
          for (final (name, secs) in SoundService.soundCatalog)
            ListTile(
              dense: true,
              title: Text(name, style: const TextStyle(fontSize: 16)),
              subtitle: Text('${secs.toStringAsFixed(2)} giây'),
              trailing: IconButton(
                icon: const Icon(Icons.play_circle_fill,
                    color: GameColors.seaDeep, size: 32),
                onPressed: () => sound.playNamed(name),
              ),
            ),
        ],
      ),
    );
  }
}
