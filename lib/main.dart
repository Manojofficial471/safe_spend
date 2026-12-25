import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'controllers/app_controller.dart';
import 'core/home_widget_sync.dart';
import 'core/kaasu_logo.dart';
import 'core/reminders.dart';
import 'core/theme.dart';
import 'core/updater.dart';
import 'data/db.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell.dart';
import 'screens/add_expense_sheet.dart';
import 'screens/scan_pay_screen.dart';
import 'screens/tools/bills_screen.dart';
import 'screens/tools/cards_screen.dart';
import 'screens/tools/catchup_screen.dart';
import 'screens/update_sheet.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.bg,
    ),
  );
  await AppDb.instance.open();
  final c = Get.put(AppController(), permanent: true);
  await c.load();
  // Reminders: taps and buttons route here; the plan is rebuilt on every
  // launch so overdue nudges, next cycles and check-ins stay current.
  Reminders.onResponse = _onReminder;
  await Reminders.init();
  await HomeWidgetSync.init();
  final autopaid = await c.runAutopay();
  c.syncReminders();
  runApp(const SafeSpendApp());
  HomeWidgetSync.listen(_onWidget);
  if (autopaid.isNotEmpty) {
    Future.delayed(const Duration(seconds: 1), () {
      Get.snackbar(
        'Autopay logged',
        autopaid.join(', '),
        snackPosition: SnackPosition.TOP,
        backgroundColor: AppColors.surface2,
        colorText: AppColors.text,
        margin: const EdgeInsets.all(12),
      );
    });
  }
  // Existing users get the one-time notification permission prompt.
  if (c.onboarded.value) {
    Future.delayed(const Duration(seconds: 2), () async {
      await c.askForReminders();
      await Updater.instance.start();
    });
  }
}

/// Home-screen widget buttons: kaasuwise://add, income, scan, nothing, quick?i=N.
void _onWidget(Uri uri) {
  final c = Get.find<AppController>();
  final ctx = Get.context;
  switch (uri.host) {
    case 'add':
      if (ctx != null) showAddExpense(ctx);
    case 'income':
      if (ctx != null) showAddExpense(ctx, income: true);
    case 'scan':
      Get.to(() => const ScanPayScreen());
    case 'nothing':
      _onReminder('checkin', 'nothing');
    case 'quick':
      final i = int.tryParse(uri.queryParameters['i'] ?? '') ?? -1;
      final list = c.quickAdds;
      if (i >= 0 && i < list.length) {
        quickLog(amount: list[i].amount, note: list[i].note, categoryId: list[i].categoryId);
      }
  }
}

/// Where each reminder (and its buttons) leads.
void _onReminder(String payload, String? action) {
  final c = Get.find<AppController>();
  final ctx = Get.context;
  final parts = payload.split(':');
  switch (parts.first) {
    case 'bills':
      Get.to(() => const BillsScreen());
    case 'card' when parts.length > 1:
      Get.to(() => CardDetailScreen(cardId: parts[1]));
    case 'checkin' when action == 'nothing':
      c.markNothingSpent().then((_) {
        Get.snackbar(
          'Nothing spent today',
          'Logging streak: ${c.loggingStreakDays} day${c.loggingStreakDays == 1 ? '' : 's'}',
          snackPosition: SnackPosition.TOP,
          backgroundColor: AppColors.surface2,
          colorText: AppColors.text,
          margin: const EdgeInsets.all(12),
        );
      });
    case 'checkin':
      if (ctx != null) showAddExpense(ctx);
    case 'meal' when parts.length > 3:
      final amount = double.tryParse(parts[2]) ?? 0;
      final note = parts.sublist(3).join(':');
      if (action == 'log' && amount > 0) {
        quickLog(amount: amount, note: note, categoryId: parts[1]);
      } else if (ctx != null) {
        showAddExpense(ctx, prefill: (amount: amount, note: note, categoryId: parts[1]));
      }
    case 'scan':
      final p = c.pendingScan.value;
      c.clearPendingScan();
      if (ctx != null && p != null) {
        showAddExpense(ctx, prefill: (amount: p.amount, note: p.name, categoryId: 'other'));
      }
    case 'update':
      if (ctx != null) showUpdateSheet(ctx);
    case 'weekly':
      Get.to(() => const CatchUpScreen());
  }
}

class SafeSpendApp extends StatelessWidget {
  const SafeSpendApp({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return GetMaterialApp(
      title: appName,
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Obx(() => c.onboarded.value ? const Shell() : const OnboardingScreen()),
    );
  }
}
