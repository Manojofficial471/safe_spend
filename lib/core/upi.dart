import 'dart:io';

import 'package:url_launcher/url_launcher.dart';

/// Data read from a merchant/person UPI QR code (upi://pay?pa=..&pn=..&am=..).
class UpiData {
  final String vpa; // UPI id, e.g. sharmastore@okaxis
  final String name;
  final double? amount;
  final String? note;
  UpiData({required this.vpa, required this.name, this.amount, this.note});

  static UpiData? tryParse(String raw) {
    final uri = Uri.tryParse(raw.trim());
    if (uri == null || uri.scheme.toLowerCase() != 'upi') return null;
    final q = uri.queryParameters;
    final pa = q['pa'];
    if (pa == null || pa.isEmpty) return null;
    return UpiData(
      vpa: pa,
      name: (q['pn'] ?? '').trim().isEmpty ? pa : Uri.decodeComponent(q['pn']!).trim(),
      amount: double.tryParse(q['am'] ?? ''),
      note: q['tn'],
    );
  }

  Map<String, String> _params(double amount, String note) => {
    'pa': vpa,
    'pn': name,
    'am': amount.toStringAsFixed(2),
    'cu': 'INR',
    if (note.isNotEmpty) 'tn': note,
  };
}

class UpiApp {
  final String label;
  final String scheme; // used on iOS
  const UpiApp(this.label, this.scheme);
}

/// On iOS there's no system chooser for `upi://`, so we offer specific apps.
const iosUpiApps = [
  UpiApp('Google Pay', 'gpay://upi/pay'),
  UpiApp('PhonePe', 'phonepe://pay'),
  UpiApp('Paytm', 'paytmmp://pay'),
  UpiApp('Any UPI app', 'upi://pay'),
];

/// Opens a UPI app with the amount pre-filled. Returns false if nothing could open it.
/// Note: the payment result is NOT reported back by UPI apps when launched
/// this way, so the caller asks the user to confirm.
Future<bool> launchUpi(UpiData d, double amount, String note, {String? iosScheme}) async {
  final base = Platform.isIOS ? (iosScheme ?? 'upi://pay') : 'upi://pay';
  final uri = Uri.parse(base).replace(queryParameters: d._params(amount, note));
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}
