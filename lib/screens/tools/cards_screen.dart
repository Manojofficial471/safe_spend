import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../controllers/app_controller.dart';
import '../../core/card_view.dart';
import '../../core/format.dart';
import '../../core/money_animations.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../expense_tile.dart';
import 'bills_screen.dart';

String ordinal(int d) {
  if (d >= 11 && d <= 13) return '${d}th';
  return '$d${switch (d % 10) {
    1 => 'st',
    2 => 'nd',
    3 => 'rd',
    _ => 'th',
  }}';
}

String _inDays(DateTime d, DateTime today) {
  final n = dayStart(d).difference(dayStart(today)).inDays;
  if (n < 0) return '${-n} day${n == -1 ? '' : 's'} overdue';
  if (n == 0) return 'today';
  if (n == 1) return 'tomorrow';
  return 'in $n days';
}

CardFace faceOf(CreditCard card) => (
  bank: card.bank,
  last4: card.last4,
  network: card.network,
  holder: Get.find<AppController>().userName.value,
);

// ───────────────────────── Cards list ─────────────────────────

class CardsScreen extends StatelessWidget {
  const CardsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Credit cards')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        onPressed: () => showCardSheet(context),
        icon: const Icon(Icons.add_card_rounded),
        label: const Text('Add card'),
      ),
      body: Obx(() {
        c.now.value;
        c.cardPayments.length;
        c.expenses.length;
        final cards = c.cards.toList();
        if (cards.isEmpty) {
          return const EmptyState(
            icon: Icons.credit_card_rounded,
            title: 'No cards yet',
            subtitle:
                'Add a credit card to track spends per card, bill dates, dues and interest, with reminders before the due date.',
          );
        }
        final statuses = [for (final k in cards) c.statusOf(k)];
        final owed = statuses.fold(0.0, (a, s) => a + s.outstanding);
        final dueNow = statuses.fold(0.0, (a, s) => a + s.billed);
        final limit = cards.fold(0.0, (a, k) => a + k.limit);
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            GlassCard(
              child: Row(
                children: [
                  _stat('OWED ON CARDS', money(owed)),
                  _stat('BILLS TO PAY', money(dueNow)),
                  _stat('LIMIT LEFT', money(limit - owed)),
                ],
              ),
            ),
            const SizedBox(height: 18),
            for (final (i, card) in cards.indexed) _CardRow(card: card, s: statuses[i]),
          ],
        );
      }),
    );
  }

  Widget _stat(String label, String value) => Expanded(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.muted,
            fontSize: 8,
            letterSpacing: 1.2,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          child: Text(value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
        ),
      ],
    ),
  );
}

class _CardRow extends StatelessWidget {
  final CreditCard card;
  final CardStatus s;
  const _CardRow({required this.card, required this.s});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    final today = c.now.value;
    return Padding(
      padding: const EdgeInsets.only(bottom: 22),
      child: Pressable(
        onTap: () => Get.to(() => CardDetailScreen(cardId: card.id)),
        child: Column(
          children: [
            LayoutBuilder(
              builder: (_, box) => Hero(
                tag: 'card-${card.id}',
                child: CreditCardView(
                  bank: card.bank,
                  last4: card.last4,
                  network: card.network,
                  holder: c.userName.value,
                  width: box.maxWidth,
                ),
              ),
            ),
            const SizedBox(height: 12),
            _UsageBar(used: s.outstanding, limit: card.limit),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  s.overdue
                      ? Icons.error_outline_rounded
                      : s.paid
                      ? Icons.check_circle_outline_rounded
                      : Icons.event_outlined,
                  size: 16,
                  color: s.overdue || !s.paid ? AppColors.text : AppColors.muted,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    s.paid
                        ? 'No bill due · next bill on ${DateFormat('d MMM').format(s.nextStatement)}'
                        : 'Bill ${money(s.billed)} · due ${DateFormat('d MMM').format(s.dueDate)} (${_inDays(s.dueDate, today)})',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: s.paid ? FontWeight.w500 : FontWeight.w700,
                      color: s.paid ? AppColors.muted : AppColors.text,
                    ),
                  ),
                ),
                if (!s.paid)
                  GestureDetector(
                    onTap: () => showPayCardSheet(context, card),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Pay',
                        style: TextStyle(
                          color: AppColors.onPrimary,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _UsageBar extends StatelessWidget {
  final double used, limit;
  const _UsageBar({required this.used, required this.limit});

  @override
  Widget build(BuildContext context) {
    final r = limit <= 0 ? 0.0 : (used / limit).clamp(0.0, 1.0);
    return Column(
      children: [
        Row(
          children: [
            Text(
              '${money(used)} used',
              style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            Text(
              '${money(limit - used)} of ${money(limit)} left',
              style: const TextStyle(fontSize: 10, color: AppColors.muted),
            ),
          ],
        ),
        const SizedBox(height: 6),
        ClipRRect(
          borderRadius: BorderRadius.circular(3),
          child: LinearProgressIndicator(
            value: r,
            minHeight: 5,
            color: AppColors.primary,
            backgroundColor: AppColors.surface2,
          ),
        ),
        if (r > 0.3)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              children: [
                const Icon(Icons.info_outline_rounded, size: 12, color: AppColors.muted),
                const SizedBox(width: 4),
                Text(
                  '${(r * 100).round()}% of the limit used. Under 30% is better for your credit score.',
                  style: const TextStyle(fontSize: 9, color: AppColors.muted),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

// ───────────────────────── Card detail ─────────────────────────

class CardDetailScreen extends StatelessWidget {
  final String cardId;
  const CardDetailScreen({super.key, required this.cardId});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return Obx(() {
      c.now.value;
      c.cardPayments.length;
      c.expenses.length;
      final card = c.cardById(cardId);
      if (card == null) return Scaffold(appBar: AppBar());
      final s = c.statusOf(card);
      final today = c.now.value;
      final spends = c.spendsOn(card).where((e) => !e.date.isBefore(s.cycleStart)).toList();
      final payments = c.cardPayments.where((p) => p.cardId == card.id).take(10).toList();
      final d = DateFormat('d MMM');
      return Scaffold(
        appBar: AppBar(
          title: Text(card.bank),
          actions: [
            IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => showCardSheet(context, card: card),
            ),
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _confirmDelete(context, card),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
          children: [
            LayoutBuilder(
              builder: (_, box) => Hero(
                tag: 'card-${card.id}',
                child: CreditCardView(
                  bank: card.bank,
                  last4: card.last4,
                  network: card.network,
                  holder: c.userName.value,
                  width: box.maxWidth,
                ),
              ),
            ),
            const SizedBox(height: 16),
            _UsageBar(used: s.outstanding, limit: card.limit),
            const SizedBox(height: 16),
            // The bill
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.paid ? 'NO BILL DUE' : (s.overdue ? 'BILL OVERDUE' : 'BILL TO PAY'),
                    style: const TextStyle(
                      color: AppColors.muted,
                      fontSize: 9,
                      letterSpacing: 1.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    money(s.billed),
                    style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w900),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    s.paid
                        ? 'Bill from ${d.format(s.lastStatement)} is cleared'
                        : 'Due ${d.format(s.dueDate)} (${_inDays(s.dueDate, today)}) · minimum ${money(s.minDue)}',
                    style: const TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                  if (!s.paid) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: Colors.white24),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.percent_rounded, size: 16),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Pay the full ${money(s.billed)} to keep it interest-free. Paying only the minimum costs about ${money(s.interestIfCarried)} interest a month (${card.interestRate}% a month, ${(card.interestRate * 12).toStringAsFixed(0)}% a year), and new spends lose the interest-free period.',
                              style: const TextStyle(fontSize: 10, height: 1.4),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    GradientButton(
                      label: 'Pay card bill',
                      icon: Icons.check_rounded,
                      onTap: () => showPayCardSheet(context, card),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 12),
            // Cycle facts
            GlassCard(
              child: Column(
                children: [
                  _fact(
                    Icons.loop_rounded,
                    'Billing cycle',
                    '${ordinal(card.cycleStartDay)} → ${ordinal(card.statementDay)} of next month',
                  ),
                  _fact(
                    Icons.receipt_long_outlined,
                    'Next bill generated',
                    '${d.format(s.nextStatement)} (${_inDays(s.nextStatement, today)})',
                  ),
                  _fact(
                    Icons.event_outlined,
                    'Payment due',
                    '${ordinal(card.dueDay)} · ${card.remindDays == 0 ? 'reminder on the day' : 'reminder ${card.remindDays} day${card.remindDays == 1 ? '' : 's'} before'}',
                  ),
                  _fact(Icons.shopping_bag_outlined, 'Spent this cycle', money(s.unbilled)),
                  _fact(Icons.percent_rounded, 'Interest', '${card.interestRate}% a month'),
                  _fact(
                    Icons.autorenew_rounded,
                    'Autopay',
                    card.autopay == 'off' ? 'Off' : '${card.autopayLabel} on the due date',
                    last: true,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            SectionHeader(title: 'This cycle · since ${d.format(s.cycleStart)}'),
            if (spends.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  'No spends on this card yet. Pick Card → this card when you add an expense.',
                  style: TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              )
            else
              for (final e in spends) ExpenseTile(e),
            if (payments.isNotEmpty) ...[
              const SizedBox(height: 18),
              const SectionHeader(title: 'Payments'),
              for (final p in payments)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GlassCard(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    child: GestureDetector(
                      onLongPress: () => _confirmUndoPayment(context, p),
                      child: Row(
                        children: [
                          Icon(
                            p.auto ? Icons.autorenew_rounded : Icons.check_circle_outline_rounded,
                            size: 18,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              '${p.auto ? 'Autopay' : 'Paid'} · ${relativeDay(p.date)}',
                              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                          ),
                          Text(
                            money(p.amount),
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      );
    });
  }

  Widget _fact(IconData icon, String label, String value, {bool last = false}) => Padding(
    padding: EdgeInsets.only(bottom: last ? 0 : 12),
    child: Row(
      children: [
        Icon(icon, size: 16, color: AppColors.muted),
        const SizedBox(width: 10),
        Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 11)),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            value,
            textAlign: TextAlign.right,
            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  Future<void> _confirmDelete(BuildContext context, CreditCard card) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface2,
        title: Text('Delete ${card.bank}?'),
        content: const Text(
          'Its bill payments are removed. Spends you made with it stay in your history.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    await Get.find<AppController>().deleteCard(card);
    Get.back();
  }

  Future<void> _confirmUndoPayment(BuildContext context, CardPayment p) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface2,
        title: Text('Remove ${money(p.amount)} payment?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok == true) await Get.find<AppController>().deleteCardPayment(p);
  }
}

// ───────────────────────── Pay the card bill ─────────────────────────

Future<void> showPayCardSheet(BuildContext context, CreditCard card) {
  final c = Get.find<AppController>();
  final s = c.statusOf(card);
  final custom = TextEditingController();
  return showAppSheet(
    context: context,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 24 + MediaQuery.of(ctx).viewInsets.bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pay ${card.bank}',
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 4),
          const Text(
            "Card spends were already counted when you made them, so paying the bill doesn't count twice.",
            style: TextStyle(color: AppColors.muted, fontSize: 10),
          ),
          const SizedBox(height: 16),
          _payOption(ctx, card, 'Full bill', 'No interest', s.billed),
          if (s.minDue < s.billed)
            _payOption(
              ctx,
              card,
              'Minimum due',
              '~${money(s.interestIfCarried)} interest next month',
              s.minDue,
            ),
          if (s.unbilled > 0)
            _payOption(
              ctx,
              card,
              'Everything owed',
              'Bill + ${money(s.unbilled)} spent this cycle',
              s.outstanding,
            ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: custom,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Other amount', prefixText: '₹ '),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filled(
                onPressed: () {
                  final v = double.tryParse(custom.text) ?? 0;
                  if (v > 0) _pay(ctx, card, v);
                },
                icon: const Icon(Icons.arrow_forward_rounded),
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

Widget _payOption(BuildContext ctx, CreditCard card, String title, String sub, double amount) =>
    Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        onTap: () => _pay(ctx, card, amount),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(sub, style: const TextStyle(color: AppColors.muted, fontSize: 10)),
                ],
              ),
            ),
            Text(money(amount), style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
          ],
        ),
      ),
    );

Future<void> _pay(BuildContext ctx, CreditCard card, double amount) async {
  final c = Get.find<AppController>();
  HapticFeedback.mediumImpact();
  final before = c.statusOf(card).available;
  await c.payCard(card, amount);
  if (ctx.mounted) Navigator.pop(ctx);
  final s = c.statusOf(card);
  await showMoneyAnimation(
    income: true,
    amount: amount,
    before: before,
    after: s.available,
    capacity: card.limit,
    title: 'CARD BILL PAID',
    balanceLabel: 'LIMIT AVAILABLE',
    caption: s.paid
        ? '${card.bank} bill cleared'
        : '${money(s.billed)} of the bill still to pay by ${DateFormat('d MMM').format(s.dueDate)}',
    card: faceOf(card),
  );
}

// ───────────────────────── Add / edit card ─────────────────────────

/// Returns the saved card's id (or null if cancelled).
Future<String?> showCardSheet(BuildContext context, {CreditCard? card}) => showAppSheet<String>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (_) => _CardSheet(card: card),
);

class _CardSheet extends StatefulWidget {
  final CreditCard? card;
  const _CardSheet({this.card});

  @override
  State<_CardSheet> createState() => _CardSheetState();
}

class _CardSheetState extends State<_CardSheet> {
  final c = Get.find<AppController>();
  late final CreditCard? k = widget.card;
  late final _bank = TextEditingController(text: k?.bank ?? '');
  late final _last4 = TextEditingController(text: k?.last4 ?? '');
  late final _limit = TextEditingController(text: k == null ? '' : k!.limit.toStringAsFixed(0));
  late final _rate = TextEditingController(text: k == null ? '3.5' : '${k!.interestRate}');
  late String _network = k?.network ?? 'visa';
  late int _statement = k?.statementDay ?? 5;
  late int _due = k?.dueDay ?? 25;
  late int _remind = k?.remindDays ?? 3;
  late String _autopay = k?.autopay ?? 'off';

  double get _limitV => double.tryParse(_limit.text) ?? 0;
  double get _rateV => double.tryParse(_rate.text) ?? 0;
  bool get _valid => _bank.text.trim().isNotEmpty && _limitV > 0 && _statement != _due;

  /// Days between the bill and its due date.
  int get _graceDays {
    final n = DateTime.now();
    final s = DateTime(n.year, n.month, _statement);
    final d = DateTime(n.year, n.month + (_due > _statement ? 0 : 1), _due);
    return d.difference(s).inDays;
  }

  @override
  void dispose() {
    for (final t in [_bank, _last4, _limit, _rate]) {
      t.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (!_valid) return;
    HapticFeedback.mediumImpact();
    final card = CreditCard(
      id: k?.id ?? newId(),
      bank: _bank.text.trim(),
      last4: _last4.text.trim(),
      network: _network,
      limit: _limitV,
      statementDay: _statement,
      dueDay: _due,
      interestRate: _rateV <= 0 ? 3.5 : _rateV,
      remindDays: _remind,
      autopay: _autopay,
      addedAt: k?.addedAt ?? DateTime.now(),
    );
    await c.saveCard(card);
    await c.askForReminders();
    if (mounted) Navigator.pop(context, card.id);
  }

  Future<void> _pickDay(String title, int value, ValueChanged<int> set) async {
    final d = await showAppSheet<int>(
      context: context,
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text(
              'Day of the month (it moves to the last day in shorter months)',
              style: TextStyle(color: AppColors.muted, fontSize: 10),
            ),
            const SizedBox(height: 14),
            GridView.count(
              crossAxisCount: 7,
              shrinkWrap: true,
              mainAxisSpacing: 6,
              crossAxisSpacing: 6,
              children: [
                for (var i = 1; i <= 31; i++)
                  GestureDetector(
                    onTap: () => Navigator.pop(ctx, i),
                    child: Container(
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: i == value ? AppColors.primary : AppColors.surface2,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$i',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: i == value ? AppColors.onPrimary : AppColors.text,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
    if (d != null) setState(() => set(d));
  }

  Widget _dayField(String label, int value, String hint, ValueChanged<int> set) => Expanded(
    child: Pressable(
      onTap: () => _pickDay(label, value, set),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.surface2,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: AppColors.muted, fontSize: 10)),
            const SizedBox(height: 4),
            Text(
              '${ordinal(value)} $hint',
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    void refresh(_) => setState(() {});
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              k == null ? 'Add credit card' : 'Edit card',
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 14),
            // Live preview
            Center(
              child: CreditCardView(
                bank: _bank.text.trim(),
                last4: _last4.text.trim(),
                network: _network,
                holder: c.userName.value,
                width: 260,
              ),
            ),
            const SizedBox(height: 18),
            TextField(
              controller: _bank,
              onChanged: refresh,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Card name (e.g. HDFC Millennia)'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _last4,
                    onChanged: refresh,
                    keyboardType: TextInputType.number,
                    maxLength: 4,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Last 4 digits', counterText: ''),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _limit,
                    onChanged: refresh,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: const InputDecoration(labelText: 'Credit limit', prefixText: '₹ '),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            fieldLabel('Network'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final e in cardNetworks.entries)
                  ChoiceTag(
                    label: e.value,
                    on: _network == e.key,
                    onTap: () => setState(() => _network = e.key),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            fieldLabel('Dates'),
            Row(
              children: [
                _dayField('Bill generated on', _statement, '', (v) => _statement = v),
                const SizedBox(width: 10),
                _dayField('Payment due on', _due, '', (v) => _due = v),
              ],
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: Text(
                _statement == _due
                    ? 'The bill date and due date must be different days'
                    : 'Billing cycle: ${ordinal(_statement % 31 + 1)} → ${ordinal(_statement)} of next month · $_graceDays days to pay after the bill',
                style: const TextStyle(color: AppColors.muted, fontSize: 10),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _rate,
              onChanged: refresh,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              decoration: InputDecoration(
                labelText: 'Interest rate (% a month)',
                suffixText: _rateV > 0 ? '≈ ${(_rateV * 12).toStringAsFixed(0)}% a year' : null,
              ),
            ),
            const SizedBox(height: 16),
            fieldLabel('Remind me before the due date'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (v, l) in const [
                  (0, 'On the day'),
                  (1, '1 day'),
                  (3, '3 days'),
                  (5, '5 days'),
                  (7, '1 week'),
                ])
                  ChoiceTag(label: l, on: _remind == v, onTap: () => setState(() => _remind = v)),
              ],
            ),
            const SizedBox(height: 16),
            fieldLabel('Autopay'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (v, l) in const [
                  ('off', 'Off'),
                  ('min', 'Minimum due'),
                  ('full', 'Full amount'),
                ])
                  ChoiceTag(label: l, on: _autopay == v, onTap: () => setState(() => _autopay = v)),
              ],
            ),
            if (_autopay != 'off')
              const Padding(
                padding: EdgeInsets.only(top: 8, left: 4),
                child: Text(
                  'The payment is recorded on the due date. You still get a reminder to keep the balance ready.',
                  style: TextStyle(color: AppColors.muted, fontSize: 10),
                ),
              ),
            const SizedBox(height: 22),
            GradientButton(
              label: k == null ? 'Add card' : 'Save changes',
              icon: Icons.check_rounded,
              onTap: _valid ? _save : null,
            ),
          ],
        ),
      ),
    );
  }
}
