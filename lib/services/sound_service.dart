import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/widgets.dart';

import 'asset_pack_service.dart';

/// Âm thanh game «Đảo nhạc cụ» (DESIGN F1): bộ file tổng hợp bằng
/// `tools/gen_sounds.py` — marimba/kalimba/chuông trên thang ngũ cung C.
/// Độ to tương đối đã nằm trong file, SFX phát ở volume 1.0.
///
/// Quy tắc phát (F1.3):
/// - Đúng câu thứ n liên tiếp → `correct_{min(n,6)}` (thang nốt sẵn
///   trong file, không dùng setPlaybackRate).
/// - Chống chồng tiếng: 3 kênh SFX luân phiên (tối đa 3 tiếng cùng
///   lúc), `coin` cách nhau ≥ 70 ms, `tap` ≥ 40 ms; âm «Lớn» phát thì
///   dừng `coin` đang ngân.
/// - Ducking: âm «Lớn» phát → nhạc xuống 0,05 trong 300 ms, giữ suốt
///   âm đó, lên lại 0,15 trong 800 ms.
/// - Nhạc nền + sóng chỉ ở bản đồ/màn đảo: vào màn Học/câu hỏi thì
///   tắt dần 400 ms, quay ra bật dần 800 ms. App xuống nền thì dừng,
///   mở lại thì tiếp tục.

/// File tiếng đúng cho câu đúng liên tiếp thứ [combo] (1-based).
String correctFileForCombo(int combo) {
  final n = combo < 1 ? 1 : (combo > 6 ? 6 : combo);
  return 'correct_$n.ogg';
}

/// Chống chồng tiếng: đủ khoảng cách tối thiểu mới phát tiếp.
bool gapOk(int lastPlayedMs, int nowMs, int minGapMs) =>
    nowMs - lastPlayedMs >= minGapMs;

class SoundService with WidgetsBindingObserver {
  SoundService()
      : _sfx = [AudioPlayer(), AudioPlayer(), AudioPlayer()],
        _waves = AudioPlayer(),
        _music = AudioPlayer() {
    // KHÔNG dùng PlayerMode.lowLatency cho SFX: trên Android chế độ
    // đó nạp file vào SoundPool mỗi lần play() mà không giải phóng,
    // phát khoảng 7–8 tiếng liên tiếp (mini game càng nhanh) là
    // hết tiếng hẳn (anh báo 10/12/2026). Chế độ thường + stop()
    // trước mỗi lần phát dùng lại được vô hạn.
    WidgetsBinding.instance.addObserver(this);
    _preload();
  }

  final List<AudioPlayer> _sfx;
  final AudioPlayer _waves;
  final AudioPlayer _music;
  int _nextSfx = 0;
  int _coinPlayer = -1;
  bool _enabled = true;
  bool _musicEnabled = true;
  bool _musicWanted = false;
  bool _wavesWanted = false;

  /// Âm lượng nhạc nền (mặc định 0,15 — thanh trượt ở màn Thử âm
  /// thanh chỉnh trực tiếp biến này).
  double musicBaseVolume = 0.15;

  /// Âm lượng nhạc hiện tại (tự theo dõi vì audioplayers không có
  /// getVolume) — điểm bắt đầu cho mọi lần fade.
  double _musicVolume = 0.15;
  static const _wavesVolume = 0.25;
  static const _duckVolume = 0.05;

  Timer? _fadeTimer;
  Timer? _duckTimer;
  final Map<String, int> _lastPlayedMs = {};

  // Độ dài (ms) các âm «Lớn» — để giữ ducking suốt âm.
  static const _bigDurationsMs = {
    'chest.ogg': 2600,
    'badge.ogg': 2500,
    'boss_defeat.ogg': 2770,
    'unlock.ogg': 2170,
    'bottle.ogg': 1900,
  };

  bool get enabled => _enabled;

  set enabled(bool value) {
    _enabled = value;
    if (!value) {
      stopWaves();
      stopMusic();
    }
  }

  bool get musicEnabled => _musicEnabled;

  set musicEnabled(bool value) {
    _musicEnabled = value;
    if (!value) {
      _music.stop();
    } else if (_musicWanted) {
      startMusic();
    }
  }

  static const _sfxFiles = [
    'tap.ogg',
    'correct.ogg',
    'correct_1.ogg',
    'correct_2.ogg',
    'correct_3.ogg',
    'correct_4.ogg',
    'correct_5.ogg',
    'correct_6.ogg',
    'wrong.ogg',
    'combo.ogg',
    'coin.ogg',
    'star.ogg',
    'chest.ogg',
    'buy.ogg',
    'unlock.ogg',
    'quest_done.ogg',
    'bottle.ogg',
    'badge.ogg',
    'boss_hit.ogg',
    'boss_defeat.ogg',
    'fish_catch.ogg',
    'cannon.ogg',
    'barrel_pop.ogg',
  ];

  /// Danh sách file cho màn Thử âm thanh (tên, độ dài giây đã đo).
  static const soundCatalog = <(String, double)>[
    ('tap', 0.12),
    ('correct_1', 0.78),
    ('correct_2', 0.77),
    ('correct_3', 0.79),
    ('correct_4', 0.81),
    ('correct_5', 0.80),
    ('correct_6', 0.78),
    ('wrong', 0.38),
    ('combo', 1.43),
    ('coin', 0.65),
    ('star', 1.65),
    ('chest', 2.60),
    ('buy', 0.90),
    ('unlock', 2.17),
    ('quest_done', 1.21),
    ('bottle', 1.90),
    ('badge', 2.50),
    ('boss_hit', 0.24),
    ('boss_defeat', 2.77),
    ('fish_catch', 0.55),
    ('cannon', 0.50),
    ('barrel_pop', 0.55),
    ('waves', 12.0),
    ('music_sea', 45.7),
  ];

  Future<void> _preload() async {
    try {
      await AudioCache.instance.loadAll([
        for (final f in _sfxFiles) 'sounds/$f',
        'sounds/waves.ogg',
        'sounds/music_sea.ogg',
      ]);
    } catch (_) {
      // Nạp trước thất bại thì phát trực tiếp lúc cần.
    }
  }

  int _nowMs() => DateTime.now().millisecondsSinceEpoch;

  Future<void> _play(String file, {int minGapMs = 0}) async {
    if (!_enabled) return;
    final now = _nowMs();
    if (minGapMs > 0 &&
        !gapOk(_lastPlayedMs[file] ?? -1000000, now, minGapMs)) {
      return;
    }
    _lastPlayedMs[file] = now;
    final idx = _nextSfx;
    _nextSfx = (_nextSfx + 1) % _sfx.length;
    if (file == 'coin.ogg') _coinPlayer = idx;
    try {
      await _sfx[idx].stop();
      await _sfx[idx].play(AssetSource('sounds/$file'));
    } catch (_) {
      // Kênh này kẹt thì thay kênh mới, lần phát sau lại có tiếng.
      try {
        await _sfx[idx].dispose();
      } catch (_) {}
      _sfx[idx] = AudioPlayer();
    }
    final bigMs = _bigDurationsMs[file];
    if (bigMs != null) {
      _stopCoin();
      _duck(bigMs);
    }
  }

  void _stopCoin() {
    if (_coinPlayer >= 0) {
      _sfx[_coinPlayer].stop().catchError((_) => null);
      _coinPlayer = -1;
    }
  }

  /// Hạ nhạc xuống 0,05 trong 300 ms, giữ [holdMs], lên lại trong 800 ms.
  void _duck(int holdMs) {
    if (!_musicWanted || !_musicEnabled) return;
    _duckTimer?.cancel();
    _fadeMusicTo(_duckVolume, 300);
    _duckTimer = Timer(Duration(milliseconds: holdMs), () {
      _fadeMusicTo(musicBaseVolume, 800);
    });
  }

  void _fadeMusicTo(double target, int ms) {
    _fadeTimer?.cancel();
    final steps = (ms / 40).ceil();
    var step = 0;
    final start = _musicVolume;
    _fadeTimer = Timer.periodic(const Duration(milliseconds: 40), (t) async {
      try {
        step++;
        final v = start + (target - start) * (step / steps);
        _musicVolume = v.clamp(0.0, 1.0);
        await _music.setVolume(_musicVolume);
        if (step >= steps) t.cancel();
      } catch (_) {
        t.cancel();
      }
    });
  }

  /// Tiếng đúng theo thang combo: câu đúng liên tiếp thứ [combo].
  Future<void> playCorrect({int combo = 1}) =>
      _play(correctFileForCombo(combo));

  Future<void> playWrong() => _play('wrong.ogg');
  Future<void> playTap() => _play('tap.ogg', minGapMs: 40);
  Future<void> playCombo() => _play('combo.ogg');
  Future<void> playChest() => _play('chest.ogg');
  Future<void> playStar() => _play('star.ogg');
  Future<void> playCoin() => _play('coin.ogg', minGapMs: 70);
  Future<void> playBuy() => _play('buy.ogg');
  Future<void> playUnlock() => _play('unlock.ogg');
  Future<void> playQuestDone() => _play('quest_done.ogg');
  Future<void> playBottle() => _play('bottle.ogg');
  Future<void> playBadge() => _play('badge.ogg');
  Future<void> playBossHit() => _play('boss_hit.ogg');
  Future<void> playBossDefeat() => _play('boss_defeat.ogg');
  Future<void> playFishCatch() => _play('fish_catch.ogg');
  Future<void> playCannon() => _play('cannon.ogg');
  Future<void> playBarrelPop() => _play('barrel_pop.ogg');

  /// Phát một file bất kỳ theo tên (màn Thử âm thanh).
  Future<void> playNamed(String name) => _play('$name.ogg');

  /// Sóng biển nền: vòng lặp nhẹ ở bản đồ.
  Future<void> startWaves() async {
    _wavesWanted = true;
    if (!_enabled) return;
    try {
      await _waves.setReleaseMode(ReleaseMode.loop);
      await _waves.setVolume(_wavesVolume);
      await _waves.play(AssetSource('sounds/waves.ogg'));
    } catch (_) {
      // Bỏ qua lỗi âm thanh.
    }
  }

  Future<void> stopWaves() async {
    _wavesWanted = false;
    try {
      await _waves.stop();
    } catch (_) {
      // Bỏ qua lỗi âm thanh.
    }
  }

  /// Nhạc nền event (phase event): đường dẫn trong gói asset, vd
  /// `assets/sounds/music_jingle_bells.ogg`; null = nhạc thường.
  /// Chỉ dùng khi file đã tải về máy — chưa có thì nhạc thường.
  /// Công tắc nhạc ở góc phụ huynh tắt cả nhạc event như nhạc thường.
  String? _eventMusicPath;

  void setEventMusic(String? assetPath) {
    _eventMusicPath = assetPath;
    if (_musicWanted && _enabled && _musicEnabled) {
      startMusic();
    }
  }

  Source _musicSource() {
    final path = _eventMusicPath;
    if (path != null) {
      final file = AssetPackCache.fileFor(path);
      if (file != null) return DeviceFileSource(file.path);
    }
    return AssetSource('sounds/music_sea.ogg');
  }

  /// Nhạc nền nhẹ ở bản đồ/màn đảo (âm lượng thấp, lặp vòng).
  /// Event đang mở + có nhạc event đã tải về thì phát nhạc event.
  Future<void> startMusic() async {
    _musicWanted = true;
    if (!_enabled || !_musicEnabled) return;
    try {
      await _music.setReleaseMode(ReleaseMode.loop);
      _musicVolume = musicBaseVolume;
      await _music.setVolume(_musicVolume);
      await _music.play(_musicSource());
    } catch (_) {
      // Bỏ qua lỗi âm thanh.
    }
  }

  Future<void> stopMusic() async {
    _musicWanted = false;
    try {
      await _music.stop();
    } catch (_) {
      // Bỏ qua lỗi âm thanh.
    }
  }

  /// Vào màn Học/câu hỏi: tắt dần nhạc + sóng trong 400 ms rồi dừng.
  Future<void> pauseAmbience() async {
    _duckTimer?.cancel();
    _fadeMusicTo(0, 400);
    try {
      await _waves.setVolume(0);
    } catch (_) {}
    Timer(const Duration(milliseconds: 420), () async {
      try {
        await _music.pause();
        await _waves.pause();
      } catch (_) {
        // Bỏ qua lỗi âm thanh.
      }
    });
  }

  /// Quay ra bản đồ/màn đảo: phát tiếp, bật dần trong 800 ms.
  Future<void> resumeAmbience() async {
    if (!_enabled) return;
    try {
      if (_wavesWanted) {
        if (_waves.state == PlayerState.paused) {
          await _waves.setVolume(0);
          await _waves.resume();
        }
        await _waves.setVolume(_wavesVolume);
      }
      if (!_musicWanted || !_musicEnabled) return;
      if (_music.state == PlayerState.paused) {
        _musicVolume = 0;
        await _music.setVolume(0);
        await _music.resume();
        _fadeMusicTo(musicBaseVolume, 800);
      } else if (_music.state != PlayerState.playing) {
        await startMusic();
      }
    } catch (_) {
      // Bỏ qua lỗi âm thanh.
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _waves.pause();
      _music.pause();
    } else if (state == AppLifecycleState.resumed) {
      if (_wavesWanted) _waves.resume();
      if (_musicWanted) _music.resume();
    }
  }

  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fadeTimer?.cancel();
    _duckTimer?.cancel();
    for (final p in _sfx) {
      p.dispose();
    }
    _waves.dispose();
    _music.dispose();
  }
}
