import 'package:flutter/material.dart';

import '../services/database_service.dart';

/// Hộp nhập PIN 4 số dùng chung (màn chọn hồ sơ, đổi bé).
/// Trả PIN đã nhập hoặc null khi hủy.
Future<String?> askPinDialog(
  BuildContext context, {
  required String title,
  required String hint,
  String confirmLabel = 'Vào',
}) async {
  final controller = TextEditingController();
  String? error;
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setLocal) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(hint),
            const SizedBox(height: 12),
            TextField(
              key: const ValueKey('pin-input'),
              controller: controller,
              keyboardType: TextInputType.number,
              obscureText: true,
              maxLength: 4,
              autofocus: true,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 28, letterSpacing: 12),
              decoration: InputDecoration(
                counterText: '',
                errorText: error,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (_) {
                if (isValidPin(controller.text.trim())) {
                  Navigator.of(ctx).pop(controller.text.trim());
                } else {
                  setLocal(() => error = 'PIN gồm đúng 4 số nhé.');
                }
              },
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          ElevatedButton(
            key: const ValueKey('pin-confirm'),
            onPressed: () {
              if (isValidPin(controller.text.trim())) {
                Navigator.of(ctx).pop(controller.text.trim());
              } else {
                setLocal(() => error = 'PIN gồm đúng 4 số nhé.');
              }
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    ),
  );
  // Không dispose ngay: hộp thoại còn chạy hiệu ứng đóng.
  return result;
}
