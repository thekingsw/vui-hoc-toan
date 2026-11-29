import 'package:flutter/foundation.dart';

import 'outfits.dart';

/// Trạng thái linh vật (F9 mục 3.1). Hành vi chi tiết theo từng
/// trạng thái ở máy trạng thái (bước 2); bước 1 dùng tryOn/bought/
/// browse + ba hoạt cảnh.
enum MascotState {
  idle,
  browse,
  tryOn,
  bought,
  cantAfford,
  cheer,
  cool,
  spin,
  dance,
  comfort,

  /// Đúng 1 câu / mở thư: happy 0,6 s kèm nhảy nhẹ (F9 mục 3.3).
  happyHop,

  /// Sai 1 câu / mở gợi ý: think 1,0 s (F9 mục 3.3).
  thinkHold,
}

/// Một sự kiện phản ứng linh vật phát qua `mascotReactionProvider`
/// (F9 mục 3.3): màn nào đang hiện linh vật thì lắng nghe và chạy.
class MascotReaction {
  const MascotReaction(this.state, {this.outfit, this.bubbleText, this.seq = 0});

  final MascotState state;
  final Outfit? outfit;
  final String? bubbleText;

  /// Số thứ tự tăng dần để phân biệt hai sự kiện giống nhau liên tiếp.
  final int seq;
}

/// Điều khiển linh vật từ bên ngoài (thay GlobalKey — F9 mục 2.3).
class MascotController extends ChangeNotifier {
  MascotState _state = MascotState.idle;
  Outfit? _outfit;
  String? _bubbleText;
  int _counter = 0;

  MascotState get state => _state;
  Outfit? get outfit => _outfit;

  /// Chữ trong bong bóng trên đầu linh vật (cantAfford).
  String? get bubbleText => _bubbleText;
  int get counter => _counter;

  void play(MascotState s, {Outfit? outfit, String? bubbleText}) {
    _state = s;
    _outfit = outfit;
    _bubbleText = bubbleText;
    _counter++;
    notifyListeners();
  }
}
