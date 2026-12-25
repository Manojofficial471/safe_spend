import 'dart:io';

import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:url_launcher/url_launcher_string.dart';

/// Data read from a merchant/person UPI QR code (upi://pay?pa=..&pn=..&am=..).
class UpiData {
  final String vpa; // UPI id, e.g. sharmastore@okaxis
  final String name;
  final double? amount;
  final String? note;

  /// Everything after the `?` in the QR, exactly as the shop issued it.
  final String query;

  /// The QR carries a digital signature, so changing anything in it breaks it.
  final bool signed;

  UpiData({
    required this.vpa,
    required this.name,
    required this.query,
    this.amount,
    this.note,
    this.signed = false,
  });

  /// A signed QR with no amount: the UPI app has to ask for it.
  bool get amountTypedInUpiApp => signed && amount == null;

  /// A signed QR with an amount: it can't be changed.
  bool get amountLocked => signed && amount != null;

  static UpiData? tryParse(String raw) {
    final text = raw.trim();
    final uri = Uri.tryParse(text);
    if (uri == null || uri.scheme.toLowerCase() != 'upi') return null;
    final Map<String, String> q;
    try {
      q = uri.queryParameters;
    } catch (_) {
      return null; // broken % codes
    }
    final pa = q['pa']?.trim();
    if (pa == null || pa.isEmpty) return null;
    final am = double.tryParse(q['am'] ?? '');
    return UpiData(
      vpa: pa,
      name: _name(q['pn']) ?? pa,
      query: text.substring(text.indexOf('?') + 1),
      amount: am != null && am > 0 ? am : null,
      note: q['tn'],
      signed: (q['sign'] ?? '').isNotEmpty,
    );
  }

  static String? _name(String? pn) {
    var n = (pn ?? '').trim();
    try {
      n = Uri.decodeComponent(n).trim(); // some QRs encode the name twice
    } catch (_) {
      // A plain % in the name, like "100% Fresh".
    }
    return n.isEmpty ? null : n;
  }

  /// The link to hand to a UPI app. The shop's own details (merchant code,
  /// order reference, signature) are passed on untouched: without them UPI apps
  /// treat the payment as coming from an unknown third party. Only the amount
  /// is filled in, and only when the QR isn't signed.
  String payLink(double pay, {String base = 'upi://pay'}) {
    var q = query;
    if (!signed && pay != amount) {
      final parts = q.split('&').where((p) => p.isNotEmpty && !p.startsWith('am=')).toList();
      parts.add('am=${pay.toStringAsFixed(2)}');
      if (!parts.any((p) => p.startsWith('cu='))) parts.add('cu=INR');
      q = parts.join('&');
    }
    return '$base?${q.replaceAll(' ', '%20')}';
  }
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

/// Opens a UPI app with the scanned QR's details. Returns false if nothing could open it.
/// Note: the payment result is NOT reported back by UPI apps when launched
/// this way, so the caller asks the user to confirm.
Future<bool> launchUpi(UpiData d, double amount, {String? iosScheme}) async {
  final base = Platform.isIOS ? (iosScheme ?? 'upi://pay') : 'upi://pay';
  try {
    return await launchUrlString(
      d.payLink(amount, base: base),
      mode: LaunchMode.externalApplication,
    );
  } catch (_) {
    return false;
  }
}

/// A UPI app on this phone that can be opened normally, with no payment link.
typedef InstalledUpiApp = ({String label, String id});

const _upiChannel = MethodChannel('kaasuwise/upi');

const _iosHomeSchemes = <InstalledUpiApp>[
  (label: 'Google Pay', id: 'gpay://'),
  (label: 'PhonePe', id: 'phonepe://'),
  (label: 'Paytm', id: 'paytmmp://'),
];

Future<List<InstalledUpiApp>> installedUpiApps() async {
  try {
    if (Platform.isIOS) {
      return [
        for (final a in _iosHomeSchemes)
          if (await canLaunchUrl(Uri.parse(a.id))) a,
      ];
    }
    final apps = await _upiChannel.invokeListMethod<Map>('list') ?? const [];
    return [for (final a in apps) (label: a['label'] as String, id: a['id'] as String)];
  } catch (_) {
    return const [];
  }
}

Future<bool> openUpiApp(InstalledUpiApp app) async {
  try {
    if (Platform.isIOS) {
      return await launchUrlString(app.id, mode: LaunchMode.externalApplication);
    }
    return await _upiChannel.invokeMethod<bool>('open', app.id) ?? false;
  } catch (_) {
    return false;
  }
}
