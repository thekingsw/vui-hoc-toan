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
}

/// Điều khiển linh vật từ bên ngoài (thay GlobalKey — F9 mục 2.3).
class MascotController extends ChangeNotifier {
  MascotState _state = MascotState.idle;
  Outfit? _outfit;
  int _counter = 0;

  MascotState get state => _state;
  Outfit? get outfit => _outfit;
  int get counter => _counter;

  void play(MascotState s, {Outfit? outfit}) {
    _state = s;
    _outfit = outfit;
    _counter++;
    notifyListeners();
  }
}
