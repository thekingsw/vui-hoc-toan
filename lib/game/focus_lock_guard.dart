import 'package:flutter/material.dart';

import '../services/focus_lock_service.dart';

/// Bọc màn làm bài (Luyện tập / Thi thử / Thử thách / Ôn lại): đang khóa thì
/// giữ màn hình sáng + gác cổng (Usage Access + màn che) kéo app về nếu bé switch
/// sang app khác, nút Back / nút quay
/// lại trong app không thoát được — bấm vào là hiện ô nhập PIN của
/// phụ huynh. Làm hết bài (màn tự chuyển sang kết quả) hoặc
/// [locked] tắt (vd boss chạy thoát, hiện nút Làm lại/Ôn bài) thì
/// gỡ khóa. PIN đúng thì gỡ khóa và thoát màn ngay.
class FocusLockGuard extends StatefulWidget {
  const FocusLockGuard({
    super.key,
    required this.child,
    required this.verifyPin,
    this.locked = true,
  });

  final Widget child;

  /// Kiểm tra PIN góc phụ huynh (màn cha truyền vào để guard không
  /// phụ thuộc provider/DB).
  final Future<bool> Function(String pin) verifyPin;

  final bool locked;

  @override
  State<FocusLockGuard> createState() => _FocusLockGuardState();
}

class _FocusLockGuardState extends State<FocusLockGuard>
    with WidgetsBindingObserver {
  bool _entered = false;
  bool _askingPin = false;
  bool _pausedWhileAskingPin = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.locked) _enter();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Chuỗi HOME -> Back hiện PIN -> HOME không nhập mã -> bấm
    // quay lại bài: hộp PIN còn treo làm bé không về được bài
    // (anh test 19/12/2026). App rời tiền cảnh lúc đang hỏi PIN
    // rồi quay lại thì đóng hộp PIN, về thẳng bài làm tiếp.
    if (_askingPin && state == AppLifecycleState.paused) {
      _pausedWhileAskingPin = true;
    } else if (state == AppLifecycleState.resumed &&
        _askingPin &&
        _pausedWhileAskingPin) {
      _pausedWhileAskingPin = false;
      Navigator.of(context, rootNavigator: true).pop(false);
    }
  }

  @override
  void didUpdateWidget(FocusLockGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.locked && !_entered) {
      _enter();
    } else if (!widget.locked && _entered) {
      _exit();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (_entered) {
      _entered = false;
      FocusLockService.exit();
    }
    super.dispose();
  }

  void _enter() {
    _entered = true;
    FocusLockService.enter().then((guardEnabled) {
      // Gác cổng chưa bật: nhắc một lần để phụ huynh biết mà bật
      // trong Góc phụ huynh, bài vẫn làm tiếp được (khóa mềm Back).
      if (!guardEnabled && mounted && widget.locked) {
        _warnGuardOff();
      }
    });
  }

  Future<void> _warnGuardOff() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Khóa cứng chưa bật 🦊'),
        content: const Text(
          'Phụ huynh vào Góc phụ huynh → «Khóa cứng khi làm bài» '
          'cấp một lần 2 quyền (vẽ trên ứng dụng khác + truy cập '
          'dữ liệu sử dụng), bé sẽ không switch sang app máy tính '
          'được nữa.',
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Làm bài tiếp'),
          ),
        ],
      ),
    );
  }

  void _exit() {
    _entered = false;
    FocusLockService.exit();
  }

  Future<void> _askPin() async {
    if (_askingPin || !mounted) return;
    _askingPin = true;
    final ok = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _PinExitDialog(verifyPin: widget.verifyPin),
    );
    _askingPin = false;
    if (ok == true && mounted) {
      _exit();
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.locked,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.locked) _askPin();
      },
      child: widget.child,
    );
  }
}

/// Hộp nhập PIN thoát bài; tự sở hữu controller để dispose đúng
/// lúc dialog rời cây (dispose sớm lúc animation đóng còn chạy
/// sẽ lỗi "used after being disposed").
class _PinExitDialog extends StatefulWidget {
  const _PinExitDialog({required this.verifyPin});

  final Future<bool> Function(String pin) verifyPin;

  @override
  State<_PinExitDialog> createState() => _PinExitDialogState();
}

class _PinExitDialogState extends State<_PinExitDialog> {
  final _controller = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final ok = await widget.verifyPin(_controller.text.trim());
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _error = 'PIN chưa đúng, thử lại nhé.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Đang làm bài mà! 🦊'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            'Làm hết bài mới ra được nhé. '
            'Phụ huynh nhập PIN để thoát giữa chừng.',
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _controller,
            keyboardType: TextInputType.number,
            obscureText: true,
            maxLength: 4,
            style: const TextStyle(fontSize: 24, letterSpacing: 8),
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
              hintText: '••••',
              counterText: '',
            ),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(_error!, style: const TextStyle(color: Colors.red)),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Làm tiếp'),
        ),
        ElevatedButton(
          onPressed: _submit,
          child: const Text('Thoát bài'),
        ),
      ],
    );
  }
}
