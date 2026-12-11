import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../controllers/app_controller.dart';
import 'format.dart';
import 'reminders.dart' show shortDate;

/// Home-screen widget (iOS WidgetKit + Android AppWidget). The app writes a
/// small snapshot; the widget only reads it. Taps open kaasuwise://… links.
class HomeWidgetSync {
  HomeWidgetSync._();

  static const appGroup = 'group.com.safespend.safeSpend';
  static const iOSKind = 'GullakWidget';
  static const androidProvider = 'com.safespend.safe_spend.GullakWidgetProvider';

  static bool get _supported => !kIsWeb && (Platform.isIOS || Platform.isAndroid);

  static Future<void> init() async {
    if (!_supported) return;
    try {
      if (Platform.isIOS) await HomeWidget.setAppGroupId(appGroup);
    } catch (e) {
      debugPrint('Home widget unavailable: $e');
    }
  }

  /// Writes the current numbers and asks the widgets to redraw.
  static Future<void> push(AppController c) async {
    if (!_supported) return;
    try {
      final now = DateTime.now();
      final limit = c.todayLimit;
      final left = c.leftToday;
      final quick = c.quickAdds.take(3).toList();

      // Soonest bill or card due in the next 7 days.
      String next = '';
      final bill = c.upcomingBills.firstOrNull;
      DateTime? nextAt;
      if (bill != null && bill.daysUntil(now) <= 7) {
        next = '${bill.name} ${money(bill.amount)} · ${_when(bill.nextDue, now)}';
        nextAt = bill.nextDue;
      }
      for (final k in c.cards) {
        final s = c.statusOf(k);
        if (s.paid || s.dueDate.difference(dayStart(now)).inDays > 7) continue;
        if (nextAt == null || s.dueDate.isBefore(nextAt)) {
          next = '${k.bank} card ${money(s.billed)} · ${_when(s.dueDate, now)}';
          nextAt = s.dueDate;
        }
      }

      final data = <String, Object>{
        'day': DateFormat('yyyy-MM-dd').format(now),
        'safeToday': money(left < 0 ? 0 : left),
        'overToday': left < 0 ? money(-left) : '',
        'safePct': limit <= 0 ? 0 : ((left / limit).clamp(0.0, 1.0) * 100).round(),
        'spentToday': money(c.spentToday),
        'safeTomorrow': money(c.tomorrowLimit),
        'coins': money(c.availableThisMonth),
        'streak': c.loggingStreakDays,
        'loggedToday': c.loggedToday,
        'next': next,
        'quickCount': quick.length,
        for (final (i, q) in quick.indexed) ...{
          'quick${i}Label': q.note,
          'quick${i}Amount': money(q.amount),
        },
        'updated': DateFormat('h:mm a').format(now),
      };
      for (final e in data.entries) {
        await HomeWidget.saveWidgetData(e.key, e.value);
      }
      await HomeWidget.updateWidget(iOSName: iOSKind, qualifiedAndroidName: androidProvider);
    } catch (e) {
      debugPrint('Could not update home widget: $e');
    }
  }

  static String _when(DateTime due, DateTime now) {
    final d = dayStart(due).difference(dayStart(now)).inDays;
    if (d < 0) return 'overdue';
    if (d == 0) return 'due today';
    if (d == 1) return 'due tomorrow';
    return 'due ${shortDate(due)}';
  }

  /// Calls [onTap] for the link that launched the app and for later taps.
  static Future<void> listen(void Function(Uri uri) onTap) async {
    if (!_supported) return;
    try {
      HomeWidget.widgetClicked.listen((u) {
        if (u != null) onTap(u);
      });
      final first = await HomeWidget.initiallyLaunchedFromHomeWidget();
      if (first != null) {
        Future.delayed(const Duration(milliseconds: 600), () => onTap(first));
      }
    } catch (e) {
      debugPrint('Home widget taps unavailable: $e');
    }
  }
}
