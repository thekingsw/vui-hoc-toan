// Helper cho test sau khi gỡ ảnh khỏi APK (2026-12-05): trỏ
// AssetPackCache vào thư mục `assets/` trên đĩa của repo để
// GameImage nạp ảnh thật bằng FileImage (đúng cơ chế app dùng
// với gói asset tải về), thay vì AssetImage trong bundle.
// Gọi [useDiskAssets] trong setUp/setUpAll của test nào dựng
// widget có ảnh; [clearDiskAssets] ở tearDown nếu cần.
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:toan_lop_5/services/asset_pack_service.dart';

/// Quét toàn bộ file trong `assets/` trên đĩa và đăng ký vào
/// AssetPackCache với thư mục gốc là thư mục chạy test (app/).
void useDiskAssets() {
  final root = Directory.current.path;
  final assetsDir = Directory(p.join(root, 'assets'));
  final paths = <String>{};
  if (assetsDir.existsSync()) {
    for (final e in assetsDir.listSync(recursive: true)) {
      if (e is File && !e.path.endsWith('.b64')) {
        paths.add(p.relative(e.path, from: root).replaceAll('\\', '/'));
      }
    }
  }
  AssetPackCache.debugSet(root, paths);
}

void clearDiskAssets() => AssetPackCache.debugClear();
