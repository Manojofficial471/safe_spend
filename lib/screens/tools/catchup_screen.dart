import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../controllers/app_controller.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import 'bills_screen.dart';

/// Weekly catch-up: compare the real bank balance with what the app expects
/// and log whatever was missed.
class CatchUpScreen extends StatefulWidget {
  const CatchUpScreen({super.key});

  @override
  State<CatchUpScreen> createState() => _CatchUpScreenState();
}

class _CatchUpScreenState extends State<CatchUpScreen> {
  final c = Get.find<AppController>();
  final _balance = TextEditingController();
  final _part = TextEditingController();
  bool _salary = false;
  bool _checked = false;
  String _cat = 'other';

  double get _actual => double.tryParse(_balance.text) ?? -1;

  @override
  void dispose() {
    _balance.dispose();
    _part.dispose();
    super.dispose();
  }

  double? get _gap {
    final e = c.expectedBalance(salaryCame: _salary);
    if (e == null || _actual < 0) return null;
    return e - _actual; // > 0: money left the bank without being logged
  }

  Future<void> _finish() async {
    HapticFeedback.mediumImpact();
    await c.recordBalance(_actual);
    if (!mounted) return;
    Navigator.pop(context);
    Get.snackbar(
      'Balance saved',
      "Next week's catch-up starts from ${money(_actual)}",
      snackPosition: SnackPosition.TOP,
      backgroundColor: AppColors.surface2,
      colorText: AppColors.text,
      margin: const EdgeInsets.all(12),
    );
  }

  Future<void> _addMissed(double amount) async {
    if (amount <= 0) return;
    HapticFeedback.mediumImpact();
    await c.addExpense(
      amount: amount,
      categoryId: _cat,
      note: 'Missed spends',
      isWant: categoryById(_cat).defaultWant,
    );
    _part.clear();
    setState(() {});
  }

  Future<void> _addIncome(double amount) async {
    HapticFeedback.mediumImpact();
    await c.addIncome(amount: amount, note: 'Found in catch-up');
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final last = c.lastBalance.value;
    final gap = _checked ? _gap : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Weekly catch-up')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          GlassCard(
            child: Row(
              children: [
                const IconBadge(Icons.account_balance_outlined, filled: true),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    last == null
                        ? "Enter your bank balance once. Next time, KaasuWise compares it with what you logged and finds the spends you missed."
                        : 'Last time (${DateFormat('d MMM').format(last.at)}) your balance was ${money(last.amount)}. Enter it again to find anything you missed since.',
                    style: const TextStyle(fontSize: 11, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _balance,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() => _checked = false),
            style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
            decoration: const InputDecoration(
              labelText: 'Bank balance right now',
              prefixText: '₹ ',
            ),
          ),
          if (last != null) ...[
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface2,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SwitchListTile(
                value: _salary,
                onChanged: (v) => setState(() => _salary = v),
                activeThumbColor: AppColors.onPrimary,
                activeTrackColor: AppColors.primary,
                title: const Text(
                  'Salary came in since then',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                subtitle: Text(
                  'Adds ${money(c.monthlyIncome.value)} to what we expect',
                  style: const TextStyle(color: AppColors.muted, fontSize: 10),
                ),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (last == null)
            GradientButton(
              label: 'Save balance',
              icon: Icons.check_rounded,
              onTap: _actual >= 0 ? _finish : null,
            )
          else if (!_checked)
            GradientButton(
              label: 'Check',
              icon: Icons.search_rounded,
              onTap: _actual >= 0 ? () => setState(() => _checked = true) : null,
            )
          else if (gap != null)
            ..._result(gap),
          const SizedBox(height: 20),
          const Text(
            'Cash and credit card spends are left out: they don\'t leave your bank account. Card bill payments are counted.',
            style: TextStyle(color: AppColors.muted, fontSize: 10, height: 1.4),
          ),
        ],
      ),
    );
  }

  List<Widget> _result(double gap) {
    final expected = c.expectedBalance(salaryCame: _salary)!;
    if (gap.abs() < 1) {
      return [
        GlassCard(
          child: Column(
            children: [
              const Icon(Icons.verified_outlined, size: 36),
              const SizedBox(height: 8),
              const Text(
                'All accounted for',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Your balance matches what you logged (${money(expected)}).',
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        GradientButton(label: 'Done', icon: Icons.check_rounded, onTap: _finish),
      ];
    }
    if (gap < 0) {
      return [
        GlassCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${money(-gap)} more than expected',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'We expected ${money(expected)}. Maybe some income wasn\'t logged, or a refund came in.',
                style: const TextStyle(color: AppColors.muted, fontSize: 11),
              ),
              const SizedBox(height: 14),
              GradientButton(
                label: 'Add ${money(-gap)} as income',
                icon: Icons.south_rounded,
                onTap: () => _addIncome(-gap),
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        TextButton(onPressed: _finish, child: const Text('Skip and save balance')),
      ];
    }
    final part = double.tryParse(_part.text) ?? 0;
    return [
      GlassCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              "${money(gap)} isn't accounted for",
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              'We expected ${money(expected)}. Add it as missed spends, all at once or split by category.',
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final cat in categories.where((x) => x.id != 'bills'))
                  ChoiceTag(
                    icon: cat.icon,
                    label: cat.name,
                    on: _cat == cat.id,
                    onTap: () => setState(() => _cat = cat.id),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _part,
                    onChanged: (_) => setState(() {}),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    decoration: InputDecoration(
                      labelText: 'Part of it (optional)',
                      prefixText: '₹ ',
                      hintText: gap.toStringAsFixed(0),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            GradientButton(
              label: 'Add ${money(part > 0 ? part : gap)} to ${categoryById(_cat).name}',
              icon: Icons.add_rounded,
              onTap: () => _addMissed(part > 0 ? part.clamp(0, gap).toDouble() : gap),
            ),
          ],
        ),
      ),
      const SizedBox(height: 10),
      TextButton(onPressed: _finish, child: const Text('Leave it and save balance')),
    ];
  }
}
