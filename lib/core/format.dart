import 'package:intl/intl.dart';

final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 0);
final _moneyPaise = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);

String money(num v) => _money.format(v);

/// Like [money], but keeps the paise when there are any: for amounts to pay.
String moneyExact(num v) => v == v.roundToDouble() ? money(v) : _moneyPaise.format(v);

String hoursLabel(double hours) {
  if (hours <= 0) return '';
  if (hours < 1) return '${(hours * 60).round()} min of work';
  if (hours < 10) return '${hours.toStringAsFixed(1)} hrs of work';
  return '${hours.round()} hrs of work';
}

DateTime dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

String relativeDay(DateTime d) {
  final today = dayStart(DateTime.now());
  final diff = today.difference(dayStart(d)).inDays;
  if (diff == 0) return 'Today, ${DateFormat('h:mm a').format(d)}';
  if (diff == 1) return 'Yesterday, ${DateFormat('h:mm a').format(d)}';
  return DateFormat('d MMM, h:mm a').format(d);
}

String greeting() {
  final h = DateTime.now().hour;
  if (h < 5) return 'Up late';
  if (h < 12) return 'Good morning';
  if (h < 17) return 'Good afternoon';
  return 'Good evening';
}
