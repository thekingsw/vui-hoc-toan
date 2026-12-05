import 'package:flutter/material.dart';

import '../services/asset_pack_service.dart';

/// Nguồn ảnh cho một asset path (phase event): ưu tiên file trong
/// gói asset đã tải về máy; chưa có thì dùng asset đóng trong APK
/// (lưới an toàn đợt chuyển đổi — khi asset được gỡ khỏi APK,
/// Image.asset tự lỗi và [GameImage] hiện fallback).
ImageProvider gameImageProvider(String assetPath) {
  final file = AssetPackCache.fileFor(assetPath);
  if (file != null) return FileImage(file);
  return AssetImage(assetPath);
}

/// Ảnh game với hình vẽ bằng code dự phòng (SPEC giao diện mục 11):
/// nếu file ảnh chưa có thì hiện [fallback] để app không vỡ.
/// Từ phase event: ảnh đọc từ gói asset tải về (xem
/// [gameImageProvider]); đường dẫn giữ nguyên dạng asset path.
class GameImage extends StatelessWidget {
  const GameImage({
    super.key,
    required this.assetPath,
    required this.fallback,
    this.width,
    this.height,
    this.fit = BoxFit.contain,
  });

  final String assetPath;
  final Widget fallback;
  final double? width;
  final double? height;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    return Image(
      image: gameImageProvider(assetPath),
      width: width,
      height: height,
      fit: fit,
      errorBuilder: (_, __, ___) => SizedBox(
        width: width,
        height: height,
        child: fallback,
      ),
    );
  }
}
