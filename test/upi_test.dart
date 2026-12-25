import 'package:flutter_test/flutter_test.dart';
import 'package:safe_spend/core/upi.dart';
import 'package:safe_spend/screens/tools/split_screen.dart';

void main() {
  test('parses a merchant UPI QR', () {
    final d = UpiData.tryParse('upi://pay?pa=sharma@okaxis&pn=Sharma%20Store&am=120.50&cu=INR');
    expect(d, isNotNull);
    expect(d!.vpa, 'sharma@okaxis');
    expect(d.name, 'Sharma Store');
    expect(d.amount, 120.5);
  });

  test('falls back to VPA when no name and ignores non-UPI codes', () {
    expect(UpiData.tryParse('upi://pay?pa=abc@ybl')!.name, 'abc@ybl');
    expect(UpiData.tryParse('https://example.com'), isNull);
    expect(UpiData.tryParse('upi://pay?pn=NoId'), isNull);
  });

  test('keeps the shop details and only fills in the amount', () {
    final d = UpiData.tryParse('upi://pay?pa=shop@ybl&pn=Sharma Store&mc=5411&tr=AB+1&mode=02')!;
    expect(
      d.payLink(120.5),
      'upi://pay?pa=shop@ybl&pn=Sharma%20Store&mc=5411&tr=AB+1&mode=02&am=120.50&cu=INR',
    );
    expect(d.payLink(50, base: 'phonepe://pay'), startsWith('phonepe://pay?pa=shop@ybl'));
  });

  test('replaces an unsigned amount only when it was changed', () {
    final d = UpiData.tryParse('UPI://PAY?pa=a@ybl&am=100&cu=INR')!;
    expect(d.payLink(100), 'upi://pay?pa=a@ybl&am=100&cu=INR');
    expect(d.payLink(80), 'upi://pay?pa=a@ybl&cu=INR&am=80.00');
  });

  test('never changes a signed QR', () {
    const q = 'pa=shop@ybl&pn=Shop&mc=5411&sign=MEUC/a+b==';
    final open = UpiData.tryParse('upi://pay?$q')!;
    expect(open.payLink(99), 'upi://pay?$q');
    expect(open.amountTypedInUpiApp, isTrue);
    final fixed = UpiData.tryParse('upi://pay?am=20&$q')!;
    expect(fixed.amountLocked, isTrue);
    expect(fixed.payLink(99), 'upi://pay?am=20&$q');
  });

  test('a % in the name does not crash', () {
    expect(UpiData.tryParse('upi://pay?pa=a@ybl&pn=100%25%20Fresh')!.name, '100% Fresh');
  });

  test('split payload round-trips', () {
    final s = SplitPayload('Liam', 'Dinner', 450).encode();
    final p = SplitPayload.tryParse(s)!;
    expect(p.payer, 'Liam');
    expect(p.share, 450);
    expect(SplitPayload.tryParse('upi://pay?pa=x@y'), isNull);
  });
}
