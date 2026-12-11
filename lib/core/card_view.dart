import 'package:flutter/material.dart';

/// Card networks → display name.
const cardNetworks = <String, String>{
  'visa': 'Visa',
  'mastercard': 'Mastercard',
  'rupay': 'RuPay',
  'amex': 'Amex',
  'other': 'Other',
};

/// A graphite credit card face (monochrome): bank, chip, contactless mark,
/// masked number, holder and network mark.
class CreditCardView extends StatelessWidget {
  final String bank;
  final String last4;
  final String network;
  final String holder;
  final double width;
  const CreditCardView({
    super.key,
    required this.bank,
    required this.last4,
    required this.network,
    this.holder = '',
    this.width = 300,
  });

  @override
  Widget build(BuildContext context) {
    final w = width, h = width / 1.586;
    final u = w / 100; // 1% of width
    return Container(
      width: w,
      height: h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(u * 5),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3D3D3D), Color(0xFF1C1C1C), Color(0xFF0A0A0A)],
          stops: [0, 0.5, 1],
        ),
        border: Border.all(color: Colors.white24),
        boxShadow: const [BoxShadow(color: Colors.black87, blurRadius: 18, offset: Offset(0, 8))],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          // Soft diagonal sheen
          Positioned(
            left: -w * 0.2,
            top: -h * 0.6,
            child: Transform.rotate(
              angle: -0.6,
              child: Container(
                width: w * 0.5,
                height: h * 2.2,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withValues(alpha: 0),
                      Colors.white.withValues(alpha: 0.07),
                      Colors.white.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.all(u * 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        bank.isEmpty ? 'Credit card' : bank,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                          fontSize: u * 5.6,
                          letterSpacing: 0.3,
                        ),
                      ),
                    ),
                    Icon(Icons.contactless_outlined, color: Colors.white70, size: u * 8),
                  ],
                ),
                SizedBox(height: u * 5),
                _Chip(size: u * 13),
                const Spacer(),
                Text(
                  '••••  ••••  ••••  ${last4.isEmpty ? '0000' : last4}',
                  style: TextStyle(
                    color: Colors.white,
                    fontFamily: 'Courier',
                    fontFamilyFallback: const ['monospace'],
                    fontWeight: FontWeight.w700,
                    fontSize: u * 5.4,
                    letterSpacing: u * 0.4,
                  ),
                ),
                SizedBox(height: u * 3),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: Text(
                        holder.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Colors.white60,
                          fontSize: u * 3.6,
                          letterSpacing: u * 0.4,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    _NetworkMark(network, u),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final double size;
  const _Chip({required this.size});

  @override
  Widget build(BuildContext context) => Container(
    width: size * 1.3,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.18),
      gradient: const LinearGradient(
        colors: [Color(0xFFE6E6E6), Color(0xFF9E9E9E), Color(0xFFD0D0D0)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
    ),
    child: CustomPaint(painter: _ChipLines()),
  );
}

class _ChipLines extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = const Color(0xFF6E6E6E)
      ..strokeWidth = 1;
    canvas.drawLine(Offset(0, s.height * 0.35), Offset(s.width, s.height * 0.35), p);
    canvas.drawLine(Offset(0, s.height * 0.65), Offset(s.width, s.height * 0.65), p);
    canvas.drawLine(Offset(s.width * 0.5, 0), Offset(s.width * 0.5, s.height), p);
  }

  @override
  bool shouldRepaint(_ChipLines old) => false;
}

class _NetworkMark extends StatelessWidget {
  final String network;
  final double u;
  const _NetworkMark(this.network, this.u);

  @override
  Widget build(BuildContext context) {
    TextStyle style(double size) => TextStyle(
      color: Colors.white,
      fontSize: u * size,
      fontWeight: FontWeight.w900,
      fontStyle: FontStyle.italic,
      letterSpacing: -0.3,
    );
    return switch (network) {
      'visa' => Text('VISA', style: style(7)),
      'rupay' => Text('RuPay', style: style(6)),
      'amex' => Container(
        padding: EdgeInsets.symmetric(horizontal: u * 1.5, vertical: u * 0.6),
        decoration: BoxDecoration(border: Border.all(color: Colors.white, width: 1.2)),
        child: Text('AMEX', style: style(4.4).copyWith(fontStyle: FontStyle.normal)),
      ),
      'mastercard' => SizedBox(
        width: u * 13,
        height: u * 8,
        child: Stack(
          children: [
            Positioned(left: 0, child: _circle(u * 8, Colors.white.withValues(alpha: 0.9))),
            Positioned(right: 0, child: _circle(u * 8, Colors.white.withValues(alpha: 0.45))),
          ],
        ),
      ),
      _ => Icon(Icons.credit_card_rounded, color: Colors.white70, size: u * 8),
    };
  }

  Widget _circle(double d, Color c) => Container(
    width: d,
    height: d,
    decoration: BoxDecoration(shape: BoxShape.circle, color: c),
  );
}
