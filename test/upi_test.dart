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

  test('split payload round-trips', () {
    final s = SplitPayload('Liam', 'Dinner', 450).encode();
    final p = SplitPayload.tryParse(s)!;
    expect(p.payer, 'Liam');
    expect(p.share, 450);
    expect(SplitPayload.tryParse('upi://pay?pa=x@y'), isNull);
  });
}
