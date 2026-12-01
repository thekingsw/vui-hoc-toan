import 'dart:async';

import 'package:flutter/material.dart';

import '../theme/game_theme.dart';

/// Tờ thư của ba (DESIGN F3.3/F3.4): giấy sand viền nâu, chữ hiện
/// từng chữ 40 ký tự/giây, chạm để hiện hết ngay, ký «— Ba» kèm
/// trái tim nhỏ. Nút «Cảm ơn ba!» đóng thư.
class LetterDialog extends StatefulWidget {
  const LetterDialog({
    super.key,
    required this.text,
    required this.dateLabel,
    required this.coins,
    required this.onClose,
    this.wishLine,
  });

  final String text;
  final String dateLabel;

  /// Xu nhận được khi mở lần đầu (0 khi đọc lại).
  final int coins;
  final VoidCallback onClose;

  /// Dòng «Ba góp cho con N xu để mua {món}» khi bé có ước mơ
  /// đang chọn (F7 mục 7C gắn với F3). Null = không hiện.
  final String? wishLine;

  @override
  State<LetterDialog> createState() => _LetterDialogState();
}

class _LetterDialogState extends State<LetterDialog> {
  int _shown = 0;
  Timer? _timer;

  bool get _done => _shown >= widget.text.length;

  @override
  void initState() {
    super.initState();
    // 40 ký tự/giây = 1 ký tự mỗi 25ms.
    _timer = Timer.periodic(const Duration(milliseconds: 25), (_) {
      if (!mounted) return;
      setState(() {
        _shown++;
        if (_done) _timer?.cancel();
      });
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _showAll() {
    if (_done) return;
    _timer?.cancel();
    setState(() => _shown = widget.text.length);
  }

  @override
  Widget build(BuildContext context) {
    final shownText = widget.text.substring(0, _shown.clamp(0, widget.text.length));
    return GestureDetector(
      onTap: _showAll,
      child: Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Container(
          decoration: BoxDecoration(
            color: GameColors.sand,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: const Color(0xFF8D6E63), width: 3),
            boxShadow: const [
              BoxShadow(color: Colors.black26, blurRadius: 12, offset: Offset(0, 4)),
            ],
          ),
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.topRight,
                child: Text(
                  widget.dateLabel,
                  style: const TextStyle(
                    fontFamily: 'Nunito',
                    fontSize: 12,
                    color: GameColors.mystery,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 320),
                child: SingleChildScrollView(
                  child: Text(
                    shownText,
                    style: const TextStyle(
                      fontFamily: 'Baloo2',
                      fontSize: 24,
                      height: 1.35,
                      color: GameColors.ink,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              AnimatedOpacity(
                opacity: _done ? 1 : 0,
                duration: const Duration(milliseconds: 400),
                child: const Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Icon(Icons.favorite,
                        size: 18, color: GameColors.accent),
                    SizedBox(width: 6),
                    Text(
                      '— Ba',
                      style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontStyle: FontStyle.italic,
                        fontSize: 20,
                        color: GameColors.accent,
                      ),
                    ),
                  ],
                ),
              ),
              if (widget.coins > 0 && _done) ...[
                const SizedBox(height: 8),
                Text(
                  'Ba gửi con ${widget.coins} xu!',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontWeight: FontWeight.w700,
                    fontSize: 18,
                    color: GameColors.seaDeep,
                  ),
                ),
              ],
              if (widget.wishLine != null && _done) ...[
                const SizedBox(height: 6),
                Text(
                  widget.wishLine!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontFamily: 'Baloo2',
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    color: GameColors.accent,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              AnimatedOpacity(
                opacity: _done ? 1 : 0,
                duration: const Duration(milliseconds: 300),
                child: IgnorePointer(
                  ignoring: !_done,
                  child: FilledButton(
                    onPressed: widget.onClose,
                    style: FilledButton.styleFrom(
                      backgroundColor: GameColors.accent,
                      minimumSize: const Size.fromHeight(56),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                    ),
                    child: const Text(
                      'Cảm ơn ba!',
                      style: TextStyle(
                        fontFamily: 'Baloo2',
                        fontWeight: FontWeight.w700,
                        fontSize: 20,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
