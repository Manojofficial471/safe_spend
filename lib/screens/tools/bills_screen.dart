import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../controllers/app_controller.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/money_animations.dart';
import '../../core/reminders.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import 'cards_screen.dart';

String dueLabel(Bill b, DateTime today) {
  final d = b.daysUntil(today);
  if (d < 0) return 'Overdue by ${-d} day${d == -1 ? '' : 's'}';
  if (d == 0) return 'Due today';
  if (d == 1) return 'Due tomorrow';
  return 'Due in $d days';
}

/// Logs the payment, advances the bill and plays the entry animation.
Future<void> payBill(Bill b) async {
  final c = Get.find<AppController>();
  HapticFeedback.mediumImpact();
  final before = c.availableThisMonth;
  await c.payBill(b);
  final next = c.bills.firstWhereOrNull((x) => x.id == b.id);
  await showMoneyAnimation(
    income: false,
    amount: b.amount,
    before: before,
    after: c.availableThisMonth,
    capacity: c.moneyInThisMonth,
    title: b.isEmi ? 'EMI PAID' : 'BILL PAID',
    caption: next == null || next.finished
        ? (b.isEmi ? '${b.name} EMI fully paid off' : '${b.name} paid')
        : '${b.name} paid · next due ${DateFormat('d MMM').format(next.nextDue)}',
  );
}

class BillsScreen extends StatelessWidget {
  const BillsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Bills & EMIs')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        onPressed: () => showBillSheet(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add bill'),
      ),
      body: Obx(() {
        c.now.value;
        c.bills.length;
        final today = c.now.value;
        final active = c.upcomingBills;
        final overdue = active.where((b) => b.daysUntil(today) < 0).toList();
        final coming = active.where((b) => b.daysUntil(today) >= 0).toList();
        final done = c.bills.where((b) => b.finished).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 110),
          children: [
            _Summary(c),
            if (c.bills.isEmpty)
              const EmptyState(
                icon: Icons.receipt_long_outlined,
                title: 'No bills yet',
                subtitle:
                    'Add rent, recharges, subscriptions or loan EMIs.\n'
                    'We\'ll remind you before each one is due.',
              ),
            if (overdue.isNotEmpty) ...[
              const SizedBox(height: 24),
              const SectionHeader(title: 'Overdue'),
              for (final b in overdue) BillTile(b),
            ],
            if (coming.isNotEmpty) ...[
              const SizedBox(height: 24),
              const SectionHeader(title: 'Coming up'),
              for (final b in coming) BillTile(b),
            ],
            if (done.isNotEmpty) ...[
              const SizedBox(height: 24),
              const SectionHeader(title: 'Paid off'),
              for (final b in done) BillTile(b),
            ],
          ],
        );
      }),
    );
  }
}

class _Summary extends StatelessWidget {
  final AppController c;
  const _Summary(this.c);

  @override
  Widget build(BuildContext context) {
    final due = c.billsDueThisMonthTotal;
    final count = c.billsDueThisMonth.length;
    final emiLeft = c.bills.where((b) => b.isEmi).fold(0.0, (a, b) => a + b.remainingAmount);
    Widget cell(String value, String label) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
          ),
          Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 9)),
        ],
      ),
    );
    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'STILL TO PAY THIS MONTH',
            style: TextStyle(
              fontSize: 9,
              letterSpacing: 1.6,
              fontWeight: FontWeight.w700,
              color: AppColors.muted,
            ),
          ),
          const SizedBox(height: 4),
          AnimatedMoney(
            due,
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w900, letterSpacing: -1),
          ),
          Text(
            count == 0
                ? 'Nothing left to pay this month'
                : '$count bill${count == 1 ? '' : 's'} left',
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: AppColors.border),
          const SizedBox(height: 14),
          Row(
            children: [
              cell(money(c.availableThisMonth - due), 'Coins after bills'),
              cell(money(c.monthlyBillCommitment), 'Bills per month'),
              cell(money(emiLeft), 'EMIs left'),
            ],
          ),
        ],
      ),
    );
  }
}

/// One bill/EMI row: due status, amount and a Pay button. Tap to edit,
/// long-press for more.
class BillTile extends StatelessWidget {
  final Bill b;
  final bool compact;
  const BillTile(this.b, {super.key, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    final days = b.daysUntil(c.now.value);
    final urgent = !b.finished && days <= 2;
    final sub = b.finished
        ? 'All ${b.totalCount} EMIs paid'
        : '${DateFormat('d MMM').format(b.nextDue)} · '
              '${b.isEmi ? 'EMI ${b.paidCount + 1} of ${b.totalCount}' : b.repeatLabel}'
              '${b.autopay ? ' · Autopay' : ''}'
              '${b.cardId != null ? ' · ${c.cardById(b.cardId!)?.bank ?? 'Card'}' : ''}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
        onTap: () => showBillSheet(context, bill: b),
        child: GestureDetector(
          onLongPress: () => _actions(context, b),
          child: Column(
            children: [
              Row(
                children: [
                  IconBadge(b.icon, filled: urgent),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          b.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          sub,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: AppColors.muted, fontSize: 10),
                        ),
                        if (!b.finished) ...[
                          const SizedBox(height: 2),
                          Text(
                            dueLabel(b, c.now.value),
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: urgent ? AppColors.text : AppColors.muted,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        money(b.amount),
                        style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                      ),
                      const SizedBox(height: 6),
                      if (!b.finished)
                        Pressable(
                          onTap: () => payBill(b),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                            decoration: BoxDecoration(
                              color: urgent ? AppColors.primary : Colors.transparent,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: urgent ? AppColors.primary : AppColors.border,
                              ),
                            ),
                            child: Text(
                              'Pay',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: urgent ? AppColors.onPrimary : AppColors.text,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              if (b.isEmi && !compact) ...[
                const SizedBox(height: 12),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: b.totalCount == 0 ? 0 : b.paidCount / b.totalCount,
                    minHeight: 4,
                    backgroundColor: Colors.white10,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Text(
                      '${b.paidCount} of ${b.totalCount} paid',
                      style: const TextStyle(color: AppColors.muted, fontSize: 9),
                    ),
                    const Spacer(),
                    Text(
                      b.finished ? 'Done' : '${money(b.remainingAmount)} left',
                      style: const TextStyle(color: AppColors.muted, fontSize: 9),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  static void _actions(BuildContext context, Bill b) {
    final c = Get.find<AppController>();
    HapticFeedback.selectionClick();
    showAppSheet(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            if (!b.finished) ...[
              ListTile(
                leading: const Icon(Icons.check_circle_outline_rounded),
                title: const Text('Mark as paid'),
                subtitle: const Text('Logs it as an expense'),
                onTap: () {
                  Navigator.pop(ctx);
                  payBill(b);
                },
              ),
              ListTile(
                leading: const Icon(Icons.skip_next_outlined),
                title: const Text('Skip this time'),
                subtitle: const Text('Move to the next due date without logging'),
                onTap: () {
                  Navigator.pop(ctx);
                  c.skipBill(b);
                },
              ),
            ],
            ListTile(
              leading: const Icon(Icons.edit_outlined),
              title: const Text('Edit'),
              onTap: () {
                Navigator.pop(ctx);
                showBillSheet(context, bill: b);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Delete'),
              onTap: () {
                Navigator.pop(ctx);
                c.deleteBill(b);
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}

// ─────────────────────────── Add / edit ───────────────────────────

Future<void> showBillSheet(BuildContext context, {Bill? bill}) => showAppSheet(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _BillSheet(bill: bill),
);

class _BillSheet extends StatefulWidget {
  final Bill? bill;
  const _BillSheet({this.bill});

  @override
  State<_BillSheet> createState() => _BillSheetState();
}

class _BillSheetState extends State<_BillSheet> {
  final c = Get.find<AppController>();
  late final Bill? b = widget.bill;
  late bool _emi = b?.isEmi ?? false;
  late String _kind = b?.kind ?? 'rent';
  late final _name = TextEditingController(text: b?.name ?? '');
  late final _amount = TextEditingController(text: b == null ? '' : b!.amount.toStringAsFixed(0));
  late final _total = TextEditingController(text: b == null ? '12' : '${b!.totalCount}');
  late final _paid = TextEditingController(text: b == null ? '0' : '${b!.paidCount}');
  late DateTime _due = b?.nextDue ?? _defaultDue();
  late int _interval = b?.intervalMonths ?? 1;
  late int _remind = b?.remindDays ?? 1;
  late String _mode = b?.payMode ?? 'upi';
  late bool _autopay = b?.autopay ?? false;
  late String? _cardId = b?.cardId;

  static DateTime _defaultDue() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day).add(const Duration(days: 7));
  }

  double get _amt => double.tryParse(_amount.text) ?? 0;
  int get _totalN => int.tryParse(_total.text) ?? 0;
  int get _paidN => int.tryParse(_paid.text) ?? 0;
  bool get _valid =>
      _name.text.trim().isNotEmpty && _amt > 0 && (!_emi || (_totalN > 0 && _paidN < _totalN));

  Future<void> _pickDate() async {
    final d = await showDatePicker(
      context: context,
      initialDate: _due,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
    );
    if (d != null) setState(() => _due = d);
  }

  Future<void> _save() async {
    if (!_valid) return;
    // Bills keep their payment history; EMIs take "already paid" from the form.
    final paid = _emi ? _paidN : (b?.paidCount ?? 0);
    final bill = Bill(
      id: b?.id ?? newId(),
      name: _name.text.trim(),
      amount: _amt,
      kind: _kind,
      firstDue: DateTime(_due.year, _due.month, _due.day),
      baseIndex: paid, // the picked date is the next one due
      intervalMonths: _emi ? 1 : _interval,
      isEmi: _emi,
      totalCount: _emi ? _totalN : 0,
      paidCount: paid,
      remindDays: _remind,
      payMode: _mode,
      autopay: _autopay,
      cardId: _mode == 'card' ? _cardId : null,
    );
    final firstBill = c.bills.isEmpty;
    HapticFeedback.mediumImpact();
    if (firstBill) await Reminders.requestPermission();
    await c.saveBill(bill);
    // An autopay bill due today (or earlier) is logged right away.
    final logged = _autopay ? await c.runAutopay() : const <String>[];
    if (mounted) Navigator.pop(context);
    if (logged.isNotEmpty) {
      Get.snackbar(
        'Autopay logged',
        logged.join(', '),
        snackPosition: SnackPosition.TOP,
        backgroundColor: AppColors.surface2,
        colorText: AppColors.text,
        margin: const EdgeInsets.all(12),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              b == null ? 'New bill' : 'Edit ${b!.isEmi ? 'EMI' : 'bill'}',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            SegmentSwitch(
              left: 'Bill',
              right: 'EMI / Loan',
              rightOn: _emi,
              onChanged: (v) => setState(() {
                _emi = v;
                if (v && _kind == 'rent') _kind = 'loan';
              }),
            ),
            const SizedBox(height: 16),
            fieldLabel('Type'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in billKinds.entries)
                  ChoiceTag(
                    icon: e.value.$2,
                    label: e.value.$1,
                    on: _kind == e.key,
                    onTap: () => setState(() {
                      final old = billKinds[_kind]!.$1;
                      _kind = e.key;
                      if (_name.text.isEmpty || _name.text == old) _name.text = e.value.$1;
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: _emi ? 'Loan name (e.g. Bike loan)' : 'Name (e.g. House rent)',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              onChanged: (_) => setState(() {}),
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: InputDecoration(
                labelText: _emi ? 'EMI amount' : 'Amount',
                prefixText: '₹ ',
              ),
            ),
            if (_emi) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _total,
                      onChanged: (_) => setState(() {}),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(labelText: 'Total EMIs'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: TextField(
                      controller: _paid,
                      onChanged: (_) => setState(() {}),
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: const InputDecoration(labelText: 'Already paid'),
                    ),
                  ),
                ],
              ),
              if (_totalN > 0 && _amt > 0)
                Padding(
                  padding: const EdgeInsets.only(top: 8, left: 4),
                  child: Text(
                    _paidN >= _totalN
                        ? 'Already paid must be less than total EMIs'
                        : '${_totalN - _paidN} EMIs left · ${money((_totalN - _paidN) * _amt)} to go',
                    style: const TextStyle(color: AppColors.muted, fontSize: 10),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            fieldLabel('Next due date'),
            Pressable(
              onTap: _pickDate,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                decoration: BoxDecoration(
                  color: AppColors.surface2,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.event_outlined, size: 20),
                    const SizedBox(width: 12),
                    Text(
                      DateFormat('EEE, d MMMM yyyy').format(_due),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                    const Spacer(),
                    const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
                  ],
                ),
              ),
            ),
            if (!_emi) ...[
              const SizedBox(height: 16),
              fieldLabel('Repeats'),
              _options<int>(
                const [(1, 'Monthly'), (3, 'Quarterly'), (6, 'Half-yearly'), (12, 'Yearly')],
                _interval,
                (v) => _interval = v,
              ),
            ],
            const SizedBox(height: 16),
            fieldLabel('Remind me'),
            _options<int>(
              const [
                (0, 'On the day'),
                (1, '1 day before'),
                (3, '3 days before'),
                (7, '1 week before'),
              ],
              _remind,
              (v) => _remind = v,
            ),
            const SizedBox(height: 16),
            fieldLabel('Usually paid by'),
            _options<String>(const [('upi', 'UPI'), ('cash', 'Cash'), ('card', 'Card')], _mode, (
              v,
            ) {
              _mode = v;
              if (v == 'card' && _cardId == null && c.cards.isNotEmpty) {
                _cardId = c.cards.first.id;
              }
            }),
            if (_mode == 'card') ...[
              const SizedBox(height: 12),
              Obx(
                () => Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final card in c.cards)
                      ChoiceTag(
                        icon: Icons.credit_card_rounded,
                        label: card.label,
                        on: _cardId == card.id,
                        onTap: () => setState(() => _cardId = card.id),
                      ),
                    ChoiceTag(
                      icon: Icons.add_rounded,
                      label: c.cards.isEmpty ? 'Add a credit card' : 'Add card',
                      on: false,
                      onTap: () async {
                        final id = await showCardSheet(context);
                        if (id != null) setState(() => _cardId = id);
                      },
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                color: AppColors.surface2,
                borderRadius: BorderRadius.circular(16),
              ),
              child: SwitchListTile(
                value: _autopay,
                onChanged: (v) => setState(() => _autopay = v),
                activeThumbColor: AppColors.onPrimary,
                activeTrackColor: AppColors.primary,
                secondary: const Icon(Icons.autorenew_rounded),
                title: const Text(
                  'Autopay',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                subtitle: Text(
                  _autopay
                      ? 'Logged automatically on the due date. You get a heads-up the day before.'
                      : 'Turn on for subscriptions and auto-debit EMIs',
                  style: const TextStyle(color: AppColors.muted, fontSize: 10),
                ),
              ),
            ),
            const SizedBox(height: 22),
            GradientButton(
              label: b == null ? 'Add ${_emi ? 'EMI' : 'bill'}' : 'Save changes',
              icon: Icons.check_rounded,
              onTap: _valid ? _save : null,
            ),
          ],
        ),
      ),
    );
  }

  Widget _options<T>(List<(T, String)> items, T value, void Function(T) set) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final (v, l) in items)
        ChoiceTag(label: l, on: value == v, onTap: () => setState(() => set(v))),
    ],
  );
}

class ChoiceTag extends StatelessWidget {
  final IconData? icon;
  final String label;
  final bool on;
  final VoidCallback onTap;
  const ChoiceTag({
    super.key,
    this.icon,
    required this.label,
    required this.on,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: () {
      HapticFeedback.selectionClick();
      onTap();
    },
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: on ? AppColors.primary : AppColors.surface2,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: on ? AppColors.onPrimary : AppColors.text),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: on ? AppColors.onPrimary : AppColors.text,
            ),
          ),
        ],
      ),
    ),
  );
}

class SegmentSwitch extends StatelessWidget {
  final String left, right;
  final bool rightOn;
  final ValueChanged<bool> onChanged;
  const SegmentSwitch({
    super.key,
    required this.left,
    required this.right,
    required this.rightOn,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    Widget seg(String label, bool isRight) => Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (rightOn == isRight) return;
          HapticFeedback.selectionClick();
          onChanged(isRight);
        },
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: rightOn == isRight ? AppColors.onPrimary : AppColors.muted,
            ),
          ),
        ),
      ),
    );
    return Container(
      height: 44,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(14)),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: rightOn ? Alignment.centerRight : Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: 0.5,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),
          Row(children: [seg(left, false), seg(right, true)]),
        ],
      ),
    );
  }
}

Widget fieldLabel(String t) => Padding(
  padding: const EdgeInsets.only(left: 4, bottom: 8),
  child: Text(
    t,
    style: const TextStyle(color: AppColors.muted, fontSize: 10, fontWeight: FontWeight.w700),
  ),
);
