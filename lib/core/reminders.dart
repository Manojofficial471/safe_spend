import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// One local notification to schedule.
class Reminder {
  final int id;
  final DateTime at;
  final String title, body;

  /// Where a tap goes: bills, card:ID, checkin, meal:CATEGORY:AMOUNT:NOTE, scan, weekly.
  final String payload;

  /// Which action buttons it shows: [Reminders.checkinActions] etc.
  final String? category;
  const Reminder({
    required this.id,
    required this.at,
    required this.title,
    required this.body,
    required this.payload,
    this.category,
  });
}

/// Local reminders (bills, cards, daily check-in, nudges). Everything is
/// scheduled on the phone; nothing is sent anywhere.
class Reminders {
  Reminders._();

  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  /// Called when a reminder or one of its buttons is tapped.
  static void Function(String payload, String? action)? onResponse;

  /// iOS keeps at most 64 pending notifications per app.
  static const maxPending = 60;

  // Action-button sets (iOS categories / Android actions).
  static const checkinActions = 'checkin';
  static const logActions = 'log';
  static const billActions = 'bill';

  static NotificationDetails _details(String? category) => NotificationDetails(
    android: AndroidNotificationDetails(
      'reminders',
      'Reminders',
      channelDescription: 'Bills, card dues and gentle nudges to log your spends',
      importance: Importance.high,
      priority: Priority.high,
      actions: switch (category) {
        checkinActions => const [
          AndroidNotificationAction('nothing', 'Nothing spent', showsUserInterface: true),
          AndroidNotificationAction('add', 'Add expense', showsUserInterface: true),
        ],
        logActions => const [
          AndroidNotificationAction('log', 'Log it', showsUserInterface: true),
          AndroidNotificationAction('add', 'Change amount', showsUserInterface: true),
        ],
        billActions => const [
          AndroidNotificationAction('open', 'Mark paid', showsUserInterface: true),
        ],
        _ => null,
      },
    ),
    iOS: DarwinNotificationDetails(categoryIdentifier: category),
  );

  static Future<void> init() async {
    try {
      tzdata.initializeTimeZones();
      final local = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(local.identifier));
      const fg = {DarwinNotificationActionOption.foreground};
      await _plugin.initialize(
        settings: InitializationSettings(
          android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
          // Ask for permission only when a reminder is first needed.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestSoundPermission: false,
            requestBadgePermission: false,
            notificationCategories: [
              DarwinNotificationCategory(
                checkinActions,
                actions: [
                  DarwinNotificationAction.plain('nothing', 'Nothing spent', options: fg),
                  DarwinNotificationAction.plain('add', 'Add expense', options: fg),
                ],
              ),
              DarwinNotificationCategory(
                logActions,
                actions: [
                  DarwinNotificationAction.plain('log', 'Log it', options: fg),
                  DarwinNotificationAction.plain('add', 'Change amount', options: fg),
                ],
              ),
              DarwinNotificationCategory(
                billActions,
                actions: [DarwinNotificationAction.plain('open', 'Mark paid', options: fg)],
              ),
            ],
          ),
        ),
        onDidReceiveNotificationResponse: (r) => onResponse?.call(r.payload ?? '', r.actionId),
      );
      _ready = true;
      final launch = await _plugin.getNotificationAppLaunchDetails();
      final r = launch?.notificationResponse;
      if ((launch?.didNotificationLaunchApp ?? false) && r != null) {
        // Let the first frame build before navigating.
        Future.delayed(
          const Duration(milliseconds: 600),
          () => onResponse?.call(r.payload ?? '', r.actionId),
        );
      }
    } catch (e) {
      debugPrint('Reminders unavailable: $e');
    }
  }

  static Future<bool> requestPermission() async {
    if (!_ready) return false;
    final ios = _plugin.resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>();
    final android = _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    final ok =
        await ios?.requestPermissions(alert: true, sound: true, badge: true) ??
        await android?.requestNotificationsPermission();
    return ok ?? false;
  }

  /// Replaces every scheduled reminder with [plan] (soonest first, capped).
  static Future<void> sync(List<Reminder> plan) async {
    if (!_ready) return;
    try {
      await _plugin.cancelAll();
      final now = DateTime.now();
      final upcoming = plan.where((r) => r.at.isAfter(now)).toList()
        ..sort((a, b) => a.at.compareTo(b.at));
      for (final r in upcoming.take(maxPending)) {
        await _plugin.zonedSchedule(
          id: r.id,
          scheduledDate: tz.TZDateTime.from(r.at, tz.local),
          notificationDetails: _details(r.category),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: r.title,
          body: r.body,
          payload: r.payload,
        );
      }
    } catch (e) {
      debugPrint('Could not schedule reminders: $e');
    }
  }

  /// Shows a notification right now (new app version).
  static Future<void> show({
    required int id,
    required String title,
    required String body,
    required String payload,
  }) async {
    if (!_ready) return;
    try {
      await _plugin.show(
        id: id,
        title: title,
        body: body,
        payload: payload,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'updates',
            'App updates',
            channelDescription: 'Tells you when a new version of KaasuWise is out',
          ),
        ),
      );
    } catch (e) {
      debugPrint('Could not show notification: $e');
    }
  }

  static Future<List<String>> pending() async {
    if (!_ready) return [];
    return [
      for (final p in await _plugin.pendingNotificationRequests())
        '${p.id}: ${p.title} | ${p.body}',
    ];
  }
}

const _months = [
  'Jan',
  'Feb',
  'Mar',
  'Apr',
  'May',
  'Jun',
  'Jul',
  'Aug',
  'Sep',
  'Oct',
  'Nov',
  'Dec',
];
String shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';
