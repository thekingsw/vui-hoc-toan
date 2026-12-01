// Widget F7 mục 7C trong Cửa hàng: thanh «Ước mơ», bảng Ống heo,
// hộp tính tiền Chợ đảo. Widget thuần nhận tham số + callback để
// test được (luật F0 mục 4).

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/game_theme.dart';
import '../effects/coin_fly.dart';
import 'market_logic.dart';
import 'piggy_logic.dart';

/// Thanh «Ước mơ» trên đầu cửa hàng (F7 7C.2): «Còn N xu nữa là có
/// {món}!» + thanh tiến độ. Đủ xu thì đổi lời chúc mừng.
class WishBar extends StatelessWidget {
  const WishBar({
    super.key,
    required this.itemName,
    required this.price,
    required this.coins,
    this.onTap,
  });

  final String itemName;
  final int price;
  final int coins;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final reached = wishReached(price, coins);
    final remaining = wishRemaining(price, coins);
    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.fromLTRB(12, 4, 12, 0),
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
        decoration: BoxDecoration(
          color: GameColors.sand.withOpacity(0.55),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: GameColors.accent, width: 2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.favorite, size: 20, color: GameColors.accent),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    reached
                        ? 'Đủ xu mua $itemName rồi, con ơi!'
                        : 'Còn $remaining xu nữa là có $itemName!',
                    style: const TextStyle(
                      fontFamily: 'Baloo2',
                      fontWeight: FontWeight.w700,
                      fontSize: 16,
                      color: GameColors.ink,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: wishFraction(price, coins),
                minHeight: 12,
                backgroundColor: Colors.white.withOpacity(0.7),
                color: GameColors.accent,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '$coins / $price xu',
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontSize: 13,
                color: GameColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Bảng Ống heo (F7 7C.2): cất/rút xu, Chủ nhật nhận lãi 10%.
class PiggySheet extends StatelessWidget {
  const PiggySheet({
    super.key,
    required this.balance,
    required this.coins,
    required this.interestDue,
    required this.onDeposit,
    required this.onWithdraw,
    required this.onClaimInterest,
  });

  /// Xu đang trong heo.
  final int balance;

  /// Xu trong ví.
  final int coins;

  /// Hôm nay là Chủ nhật và chưa nhận lãi tuần này.
  final bool interestDue;

  final ValueChanged<int> onDeposit;
  final ValueChanged<int> onWithdraw;
  final VoidCallback onClaimInterest;

  @override
  Widget build(BuildContext context) {
    final interest = piggyInterest(balance);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Ống heo của con',
              style: TextStyle(
                fontFamily: 'Baloo2',
                fontWeight: FontWeight.w800,
                fontSize: 24,
                color: GameColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Cất xu vào heo để dành. Mỗi Chủ nhật, heo đẻ lãi 10% '
              '(tối đa 30 xu). Rút ra lúc nào cũng được!',
              style: TextStyle(fontFamily: 'Nunito', fontSize: 15),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: GameColors.sand.withOpacity(0.6),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  const Icon(Icons.savings,
                      size: 44, color: GameColors.accent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Trong heo: $balance xu',
                          style: const TextStyle(
                            fontFamily: 'Baloo2',
                            fontWeight: FontWeight.w700,
                            fontSize: 20,
                            color: GameColors.ink,
                          ),
                        ),
                        Text(
                          'Trong ví: $coins xu',
                          style: const TextStyle(
                              fontFamily: 'Nunito', fontSize: 14),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Có $balance xu × 10% = $interest xu lãi'
              '${interest >= piggyInterestCap ? ' (đã chạm mức tối đa 30 xu)' : ''}',
              style: const TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w700,
                fontSize: 15,
                color: GameColors.seaDeep,
              ),
            ),
            if (interestDue && interest > 0) ...[
              const SizedBox(height: 12),
              SizedBox(
                height: 56,
                child: FilledButton.icon(
                  onPressed: onClaimInterest,
                  style: FilledButton.styleFrom(
                      backgroundColor: GameColors.accent),
                  icon: const CoinWidget(size: 20),
                  label: Text(
                    'Nhận lãi Chủ nhật: +$interest xu',
                    style: const TextStyle(fontSize: 17),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Cất vào heo:',
              style: TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final amount in const [10, 50, 100])
                  _amountButton(
                    '$amount xu',
                    coins >= amount,
                    () => onDeposit(amount),
                  ),
                _amountButton(
                  'Tất cả ($coins xu)',
                  coins > 0,
                  () => onDeposit(coins),
                ),
              ],
            ),
            const SizedBox(height: 16),
            const Text(
              'Rút về ví:',
              style: TextStyle(
                fontFamily: 'Nunito',
                fontWeight: FontWeight.w700,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final amount in const [10, 50, 100])
                  _amountButton(
                    '$amount xu',
                    balance >= amount,
                    () => onWithdraw(amount),
                  ),
                _amountButton(
                  'Tất cả ($balance xu)',
                  balance > 0,
                  () => onWithdraw(balance),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _amountButton(String label, bool enabled, VoidCallback onTap) {
    return SizedBox(
      height: 56,
      child: FilledButton.tonal(
        onPressed: enabled ? onTap : null,
        child: Text(label, style: const TextStyle(fontSize: 16)),
      ),
    );
  }
}

/// Hộp tính tiền Chợ đảo (F7 7C.1): bé nhập giá sau giảm; nhập chưa
/// đúng thì linh vật gợi ý từng bước, không mất gì; vẫn mua được
/// giá gốc.
class MarketBuyDialog extends StatefulWidget {
  const MarketBuyDialog({
    super.key,
    required this.deal,
    required this.onBuyDiscounted,
    required this.onBuyOriginal,
  });

  final MarketDeal deal;

  /// Mua với giá sau giảm (đã tính đúng).
  final VoidCallback onBuyDiscounted;

  /// Mua giá gốc (không cần tính).
  final VoidCallback onBuyOriginal;

  @override
  State<MarketBuyDialog> createState() => _MarketBuyDialogState();
}

class _MarketBuyDialogState extends State<MarketBuyDialog> {
  final _controller = TextEditingController();
  int _attempts = 0;
  bool _solved = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _check() {
    final deal = widget.deal;
    if (checkDiscountAnswer(_controller.text, deal.salePrice)) {
      setState(() => _solved = true);
    } else {
      setState(() => _attempts++);
    }
  }

  @override
  Widget build(BuildContext context) {
    final deal = widget.deal;
    final hints = discountHintSteps(deal.entry.price, deal.percent);
    return AlertDialog(
      title: Text(
        'Chợ đảo: ${deal.entry.name} −${deal.percent}%',
        style: const TextStyle(
          fontFamily: 'Baloo2',
          fontWeight: FontWeight.w800,
          fontSize: 20,
          color: GameColors.ink,
        ),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Giá gốc ${deal.entry.price} xu, giảm ${deal.percent}%. '
              'Con tính xem còn bao nhiêu xu nhé!',
              style: const TextStyle(fontFamily: 'Nunito', fontSize: 16),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              enabled: !_solved,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: const TextStyle(fontSize: 20),
              decoration: const InputDecoration(
                labelText: 'Giá sau giảm (xu)',
                border: OutlineInputBorder(),
              ),
              onSubmitted: (_) => _check(),
            ),
            if (_attempts > 0 && !_solved) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: GameColors.fog,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Gần đúng rồi, mình tính từng bước nhé:',
                      style: TextStyle(
                        fontFamily: 'Nunito',
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: GameColors.seaDeep,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      hints[0],
                      style:
                          const TextStyle(fontFamily: 'Nunito', fontSize: 15),
                    ),
                    if (_attempts >= 2)
                      Text(
                        hints[1],
                        style: const TextStyle(
                            fontFamily: 'Nunito', fontSize: 15),
                      ),
                  ],
                ),
              ),
            ],
            if (_solved) ...[
              const SizedBox(height: 12),
              Text(
                'Đúng rồi! Con tiết kiệm được ${deal.savedCoins} xu.',
                style: const TextStyle(
                  fontFamily: 'Nunito',
                  fontWeight: FontWeight.w700,
                  fontSize: 16,
                  color: GameColors.correct,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Thôi, để sau'),
        ),
        TextButton(
          onPressed: widget.onBuyOriginal,
          child: Text('Mua giá gốc — ${deal.entry.price} xu'),
        ),
        SizedBox(
          height: 56,
          child: FilledButton(
            onPressed: _solved ? widget.onBuyDiscounted : _check,
            style: FilledButton.styleFrom(
                backgroundColor: GameColors.accent),
            child: Text(
              _solved ? 'Mua — ${deal.salePrice} xu' : 'Kiểm tra',
              style: const TextStyle(fontSize: 16),
            ),
          ),
        ),
      ],
    );
  }
}
