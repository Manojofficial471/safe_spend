import 'dart:convert';
import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../controllers/app_controller.dart';
import '../core/format.dart';
import '../core/habits.dart';
import '../core/icons.dart';
import '../core/money_animations.dart';
import '../core/theme.dart';
import '../core/updater.dart';
import '../core/widgets.dart';
import 'expense_tile.dart';
import 'scan_pay_screen.dart';
import 'tools/bills_screen.dart';
import 'tools/cards_screen.dart';
import 'tools/catchup_screen.dart';
import 'tools/cash_screen.dart';
import 'tools/occasions_screen.dart';
import 'tools/split_screen.dart';
import 'tools/udhaar_screen.dart';
import 'tools/wishlist_screen.dart';
import 'update_sheet.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    final tools = [
      (
        Icons.qr_code_scanner_rounded,
        'Scan & Pay',
        'Pay any UPI QR & auto-log',
        () => Get.to(() => const ScanPayScreen()),
      ),
      (
        Icons.receipt_long_outlined,
        'Bills & EMIs',
        'Reminders before due dates',
        () => Get.to(() => const BillsScreen()),
      ),
      (
        Icons.credit_card_rounded,
        'Credit cards',
        'Bill dates, dues & interest',
        () => Get.to(() => const CardsScreen()),
      ),
      (
        Icons.fact_check_outlined,
        'Weekly catch-up',
        'Find spends you forgot to log',
        () => Get.to(() => const CatchUpScreen()),
      ),
      (
        Icons.hourglass_empty_rounded,
        'Wait list',
        '48h cool-off for impulse buys',
        () => Get.to(() => const WishlistScreen()),
      ),
      (
        Icons.payments_outlined,
        'Cash wallet',
        'Count notes in your wallet',
        () => Get.to(() => const CashScreen()),
      ),
      (
        Icons.call_split_rounded,
        'Split bill',
        'Share via QR, no internet',
        () => Get.to(() => const SplitScreen()),
      ),
      (
        Icons.menu_book_rounded,
        'Udhaar',
        'Who owes whom',
        () => Get.to(() => const UdhaarScreen()),
      ),
      (
        Icons.celebration_outlined,
        'Occasions',
        'Diwali, wedding, trip budgets',
        () => Get.to(() => const OccasionsScreen()),
      ),
      (
        Icons.receipt_long_outlined,
        'Activity',
        'All expenses & income',
        () => Get.to(() => const HistoryScreen()),
      ),
      (
        Icons.settings_outlined,
        'Settings',
        'Income, budget, backup',
        () => Get.to(() => const SettingsScreen()),
      ),
    ];
    return SafeArea(
      bottom: false,
      child: Obx(() {
        c.udhaar.length;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
          children: [
            const Padding(
              padding: EdgeInsets.fromLTRB(4, 4, 4, 20),
              child: Text(
                'Toolkit',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.6),
              ),
            ),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: 1.15,
              children: [
                for (final t in tools)
                  GlassCard(
                    onTap: t.$4,
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        IconBadge(t.$1),
                        const Spacer(),
                        Text(
                          t.$2,
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          t.$3,
                          maxLines: 2,
                          style: const TextStyle(color: AppColors.muted, fontSize: 10),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            GlassCard(
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded, size: 26),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text(
                      updaterBuild
                          ? 'Private by design. No account, no servers. Your money data never leaves this phone. Internet is used only to check for updates.'
                          : 'Private by design. No account, no servers, no internet permission. Everything stays on this phone.',
                      style: TextStyle(color: AppColors.muted, height: 1.4),
                    ),
                  ),
                ],
              ),
            ),
          ],
        );
      }),
    );
  }
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final c = Get.find<AppController>();
  late final _name = TextEditingController(text: c.userName.value);
  late final _income = TextEditingController(text: c.monthlyIncome.value.toStringAsFixed(0));
  late final _budget = TextEditingController(text: c.monthlyBudget.value.toStringAsFixed(0));
  late final _hours = TextEditingController(text: c.workHoursPerMonth.value.toStringAsFixed(0));
  late final _threshold = TextEditingController(text: c.regretThreshold.value.toStringAsFixed(0));

  Future<void> _save() async {
    await c.updateSettings(
      name: _name.text.trim().isEmpty ? null : _name.text.trim(),
      income: double.tryParse(_income.text),
      budget: double.tryParse(_budget.text),
      workHours: double.tryParse(_hours.text),
      threshold: double.tryParse(_threshold.text),
    );
    HapticFeedback.mediumImpact();
    Get.back();
    Get.snackbar(
      'Saved',
      'Settings updated',
      snackPosition: SnackPosition.TOP,
      colorText: AppColors.text,
    );
  }

  Future<void> _export() async {
    final json = await c.exportJson();
    final dir = await getTemporaryDirectory();
    final file = File(
      '${dir.path}/safespend_backup_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.json',
    );
    await file.writeAsString(json);
    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'KaasuWise backup'),
    );
  }

  Future<void> _import() async {
    final files = await FilePicker.pickFiles(type: FileType.any);
    if (files.isEmpty) return;
    final ok = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Restore backup?'),
        content: const Text('This replaces ALL current data on this phone with the backup.'),
        actions: [
          TextButton(onPressed: () => Get.back(result: false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Get.back(result: true), child: const Text('Restore')),
        ],
      ),
    );
    if (ok != true) return;
    try {
      final text = utf8.decode(await files.first.readAsBytes());
      await c.importJson(text);
      Get.snackbar(
        'Restored',
        'Your data is back.',
        snackPosition: SnackPosition.TOP,
        colorText: AppColors.text,
      );
    } catch (e) {
      Get.snackbar(
        'Could not restore',
        'That file is not a valid KaasuWise backup.',
        snackPosition: SnackPosition.TOP,
        colorText: AppColors.text,
      );
    }
  }

  Widget _switch(
    IconData icon,
    String title,
    String sub,
    bool value,
    ValueChanged<bool> onChanged, {
    VoidCallback? onTap,
  }) => ListTile(
    leading: IconBadge(icon, size: 38, filled: value),
    title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
    subtitle: Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 10)),
    onTap: onTap,
    trailing: Switch(
      value: value,
      onChanged: (v) {
        HapticFeedback.selectionClick();
        onChanged(v);
      },
      activeThumbColor: AppColors.onPrimary,
      activeTrackColor: AppColors.primary,
    ),
  );

  Future<void> _checkForUpdate() async {
    final u = Updater.instance;
    if (!u.hasUpdate) {
      final reached = await u.check();
      if (!mounted) return;
      if (!reached) {
        Get.snackbar(
          'Could not check',
          'GitHub did not answer. Check your internet and try again.',
          snackPosition: SnackPosition.TOP,
          colorText: AppColors.text,
        );
        return;
      }
    }
    showUpdateSheet(context);
  }

  Future<void> _pickCheckinTime() async {
    final m = c.checkinMinute.value;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    if (t != null) c.setHabits(minute: t.hour * 60 + t.minute);
  }

  Widget _field(TextEditingController ctrl, String label, {String? prefix, String? helper}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: ctrl,
          onChanged: (_) => setState(() {}),
          keyboardType: prefix != null || helper != null
              ? TextInputType.number
              : TextInputType.name,
          decoration: InputDecoration(labelText: label, prefixText: prefix, helperText: helper),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final income = double.tryParse(_income.text) ?? 0;
    final hours = double.tryParse(_hours.text) ?? 0;
    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          _field(_name, 'Name'),
          _field(_income, 'Monthly income', prefix: '₹ '),
          _field(
            _budget,
            'Monthly spending budget',
            prefix: '₹ ',
            helper: 'Daily limit is calculated from this',
          ),
          _field(
            _hours,
            'Work hours per month',
            helper: '≈ ${hours > 0 ? money(income / hours) : '—'} per hour',
          ),
          _field(_threshold, 'Ask "worth it?" for wants above', prefix: '₹ '),
          const SizedBox(height: 8),
          GradientButton(label: 'Save', icon: Icons.check_rounded, onTap: _save),
          const SectionTitle('Entry animation'),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              'Plays when you add an expense, income or jar deposit. Tap one to preview.',
              style: TextStyle(color: AppColors.muted, fontSize: 10, height: 1.4),
            ),
          ),
          Obx(
            () => GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  for (final (i, e) in moneyAnimations.entries.indexed) ...[
                    if (i > 0) const Divider(height: 1, color: AppColors.border),
                    ListTile(
                      leading: IconBadge(e.value.$3, size: 38, filled: c.animStyle.value == e.key),
                      title: Text(e.value.$1, style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        e.value.$2,
                        style: const TextStyle(color: AppColors.muted, fontSize: 10),
                      ),
                      trailing: Icon(
                        c.animStyle.value == e.key
                            ? Icons.radio_button_checked_rounded
                            : Icons.radio_button_off_rounded,
                        color: c.animStyle.value == e.key ? AppColors.text : AppColors.muted,
                      ),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        c.setAnimStyle(e.key);
                        showMoneyAnimation(
                          style: e.key,
                          income: true,
                          amount: 1500,
                          before: 12000,
                          after: 13500,
                          capacity: 20000,
                          title: 'PREVIEW',
                          caption: '${e.value.$1} selected',
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SectionTitle('Reminders'),
          const Padding(
            padding: EdgeInsets.fromLTRB(4, 0, 4, 10),
            child: Text(
              'Gentle nudges so you never forget to log. They skip themselves when you have already logged.',
              style: TextStyle(color: AppColors.muted, fontSize: 10, height: 1.4),
            ),
          ),
          Obx(
            () => GlassCard(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  _switch(
                    Icons.nightlight_outlined,
                    'Evening check-in',
                    c.checkinOn.value
                        ? 'Every day at ${timeOfDay(c.checkinMinute.value)} · tap to change time'
                        : '"Spent anything today?" with a Nothing spent button',
                    c.checkinOn.value,
                    (v) => c.setHabits(checkin: v),
                    onTap: c.checkinOn.value ? _pickCheckinTime : null,
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _switch(
                    Icons.restaurant_outlined,
                    'Meal nudges',
                    'If you usually log lunch and haven\'t by 90 minutes later',
                    c.mealsOn.value,
                    (v) => c.setHabits(meals: v),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _switch(
                    Icons.fact_check_outlined,
                    'Weekly catch-up',
                    'Sundays at 7 PM: compare your bank balance',
                    c.weeklyOn.value,
                    (v) => c.setHabits(weekly: v),
                  ),
                  const Divider(height: 1, color: AppColors.border),
                  _switch(
                    Icons.vibration_rounded,
                    'Shake to add expense',
                    'Shake your phone in the app to open the Spend sheet',
                    c.shakeOn.value,
                    c.setShake,
                  ),
                ],
              ),
            ),
          ),
          if (Updater.enabled) ...[
            const SectionTitle('Updates'),
            Obx(() {
              final u = Updater.instance;
              final checking = u.state.value == UpdateState.checking;
              return GlassCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    _switch(
                      Icons.system_update_rounded,
                      'Check automatically',
                      'Once a day, and tells you when there is a new version',
                      u.auto.value,
                      u.setAuto,
                    ),
                    const Divider(height: 1, color: AppColors.border),
                    ListTile(
                      leading: const Icon(Icons.refresh_rounded),
                      title: Text(
                        u.hasUpdate
                            ? 'Get KaasuWise ${u.version.value}'
                            : checking
                            ? 'Checking…'
                            : 'Check for updates',
                      ),
                      subtitle: Text('You have version ${u.current.value}'),
                      onTap: checking ? null : _checkForUpdate,
                    ),
                  ],
                ),
              );
            }),
          ],
          const SectionTitle('Backup'),
          GlassCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.upload_rounded),
                  title: const Text('Export backup'),
                  subtitle: const Text('Save to Drive, Files, WhatsApp… you choose'),
                  onTap: _export,
                ),
                const Divider(height: 1, color: AppColors.border),
                ListTile(
                  leading: const Icon(Icons.download_rounded),
                  title: const Text('Restore backup'),
                  subtitle: const Text('Pick a KaasuWise .json file'),
                  onTap: _import,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'KaasuWise never uploads anything. Backups are files you control.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
