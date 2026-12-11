import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/card_view.dart';
import '../core/habits.dart';
import '../core/money_animations.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import 'tools/cards_screen.dart';

/// 2-tap quick add: type amount → tap category → Save.
Future<void> showAddExpense(
  BuildContext context, {
  bool income = false,
  ({double amount, String note, String categoryId})? prefill,
}) {
  return showAppSheet(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => AddExpenseSheet(income: income, prefill: prefill),
  );
}

/// Saves a spend straight away (quick-add chips, notification buttons) and
/// plays the entry animation.
Future<void> quickLog({
  required double amount,
  required String note,
  required String categoryId,
}) async {
  final c = Get.find<AppController>();
  HapticFeedback.mediumImpact();
  final wallet = c.availableThisMonth;
  await c.addExpense(
    amount: amount,
    categoryId: categoryId,
    note: note,
    isWant: categoryById(categoryId).defaultWant,
  );
  final left = c.leftToday;
  await showMoneyAnimation(
    income: false,
    amount: amount,
    before: wallet,
    after: c.availableThisMonth,
    capacity: c.monthlyIncome.value + c.incomeThisMonth,
    caption: left >= 0
        ? '$note logged · ${money(left)} still safe today'
        : '$note logged · tomorrow\'s limit will adjust',
  );
}

class AddExpenseSheet extends StatefulWidget {
  final bool income;
  final ({double amount, String note, String categoryId})? prefill;
  const AddExpenseSheet({super.key, this.income = false, this.prefill});

  @override
  State<AddExpenseSheet> createState() => _AddExpenseSheetState();
}

class _AddExpenseSheetState extends State<AddExpenseSheet> {
  final c = Get.find<AppController>();
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String _cat = 'food';
  bool _want = true;
  String _mode = 'upi';
  String? _occasion;
  late bool _income = widget.income;
  String _source = 'salary';
  String? _cardId;

  @override
  void initState() {
    super.initState();
    final p = widget.prefill;
    if (p != null) {
      _amount.text = p.amount == p.amount.roundToDouble()
          ? p.amount.toStringAsFixed(0)
          : p.amount.toStringAsFixed(2);
      _note.text = p.note;
      _cat = p.categoryId;
      _want = categoryById(p.categoryId).defaultWant;
    }
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  CreditCard? get _card => _mode == 'card' && _cardId != null ? c.cardById(_cardId!) : null;

  void _setMode(String m) {
    setState(() {
      _mode = m;
      if (m == 'card' && _cardId == null && c.cards.isNotEmpty) _cardId = c.cards.first.id;
    });
  }

  double get amount => double.tryParse(_amount.text) ?? 0;

  void _pickCategory(Category cat) {
    HapticFeedback.selectionClick();
    setState(() {
      _cat = cat.id;
      _want = cat.defaultWant;
    });
  }

  double get _capacity => c.monthlyIncome.value + c.incomeThisMonth;

  Future<void> _saveIncome() async {
    final value = amount;
    final before = c.availableThisMonth;
    HapticFeedback.mediumImpact();
    await c.addIncome(amount: value, source: _source, note: _note.text);
    if (!mounted) return;
    Navigator.pop(context);
    await showMoneyAnimation(
      income: true,
      amount: value,
      before: before,
      after: c.availableThisMonth,
      capacity: _capacity,
      caption: '${incomeSourceById(_source).$2} added to your coins',
    );
  }

  Future<void> _save() async {
    if (amount <= 0) return;
    if (_income) return _saveIncome();
    HapticFeedback.mediumImpact();
    final value = amount;
    final wallet = c.availableThisMonth;
    final before = c.leftToday;
    final card = _card;
    await c.addExpense(
      amount: amount,
      categoryId: _cat,
      note: _note.text,
      isWant: _want,
      payMode: _mode,
      occasionId: _occasion,
      cardId: card?.id,
    );
    if (!mounted) return;
    Navigator.pop(context);
    final left = c.leftToday;
    final msg = _occasion != null
        ? 'Added to occasion budget'
        : left >= 0
        ? '${money(left)} still safe to spend today'
        : before >= 0
        ? 'Over today\'s limit by ${money(-left)} — tomorrow adjusts automatically'
        : 'Logged. Tomorrow\'s limit will adjust.';
    await showMoneyAnimation(
      income: false,
      amount: value,
      before: wallet,
      after: c.availableThisMonth,
      capacity: _capacity,
      caption: card == null
          ? msg
          : '${card.bank}: ${money(c.statusOf(card).available)} limit left · $msg',
      title: card == null ? null : 'PAID BY CARD',
      card: card == null
          ? null
          : (bank: card.bank, last4: card.last4, network: card.network, holder: c.userName.value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final last = c.lastPaidFor(_note.text);
    final suggestions = c.noteSuggestions(_note.text);
    final hrs = c.workHours(amount);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _typeSwitch(),
            if (!_income && widget.prefill == null) _quickAdds(),
            const SizedBox(height: 8),
            // Big amount
            Center(
              child: IntrinsicWidth(
                child: TextField(
                  controller: _amount,
                  autofocus: true,
                  onChanged: (_) => setState(() {}),
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 46, fontWeight: FontWeight.w900),
                  decoration: const InputDecoration(
                    prefixText: '₹ ',
                    prefixStyle: TextStyle(
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      color: AppColors.muted,
                    ),
                    hintText: '0',
                    filled: false,
                    border: InputBorder.none,
                  ),
                ),
              ),
            ),
            if (_income)
              ..._incomeFields()
            else ...[
              // Live work-hours + over-limit warning
              AnimatedSwitcher(
                duration: 250.ms,
                child: amount <= 0
                    ? const SizedBox(height: 28)
                    : Center(
                        key: ValueKey(amount),
                        child: Wrap(
                          spacing: 8,
                          children: [
                            if (hrs > 0)
                              Pill(
                                hoursLabel(hrs),
                                color: AppColors.secondary,
                                icon: Icons.schedule_rounded,
                              ),
                            if (_occasion == null && amount > c.leftToday)
                              const Pill(
                                'Above today\'s safe limit',
                                color: AppColors.warn,
                                icon: Icons.error_outline_rounded,
                              ),
                          ],
                        ),
                      ),
              ),
              const SizedBox(height: 18),
              // Categories
              GridView.count(
                crossAxisCount: 5,
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                children: [
                  for (final cat in categories)
                    GestureDetector(
                      onTap: () => _pickCategory(cat),
                      child: AnimatedContainer(
                        duration: 220.ms,
                        decoration: BoxDecoration(
                          color: _cat == cat.id
                              ? Colors.white.withValues(alpha: 0.12)
                              : AppColors.surface2,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(
                            color: _cat == cat.id ? AppColors.primary : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              cat.icon,
                              size: 22,
                              color: _cat == cat.id ? AppColors.text : AppColors.muted,
                            ),
                            const SizedBox(height: 4),
                            Text(
                              cat.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 9, color: AppColors.muted),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
            ],
            TextField(
              controller: _note,
              onChanged: (_) => setState(() {}),
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: _income ? 'From where? (optional)' : 'What was it? (optional)',
                prefixIcon: const Icon(Icons.edit_note_rounded),
              ),
            ),
            if (!_income) ...[
              // Suggestions + price memory
              if (suggestions.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 8,
                    children: [
                      for (final s in suggestions)
                        ActionChip(
                          label: Text(s),
                          backgroundColor: AppColors.surface2,
                          side: BorderSide.none,
                          onPressed: () => setState(() => _note.text = s),
                        ),
                    ],
                  ),
                ),
              if (last != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Pill(
                    'Last time: ${money(last.amount)} · ${relativeDay(last.date)}',
                    icon: Icons.history_rounded,
                    color: amount > last.amount && amount > 0 ? AppColors.warn : AppColors.good,
                  ),
                ),
              const SizedBox(height: 16),
              // Need vs want
              Row(
                children: [
                  Expanded(child: _toggle('Need', !_want, () => setState(() => _want = false))),
                  const SizedBox(width: 10),
                  Expanded(child: _toggle('Want', _want, () => setState(() => _want = true))),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  for (final m in const [('upi', 'UPI'), ('cash', 'Cash'), ('card', 'Card')])
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 4),
                        child: _toggle(m.$2, _mode == m.$1, () => _setMode(m.$1), small: true),
                      ),
                    ),
                ],
              ),
              if (_mode == 'card') _cardPicker(),
              Obx(
                () => c.occasions.isEmpty
                    ? const SizedBox.shrink()
                    : Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: DropdownButtonFormField<String?>(
                          initialValue: _occasion,
                          dropdownColor: AppColors.surface2,
                          decoration: const InputDecoration(
                            labelText: 'Occasion budget (kept out of daily limit)',
                          ),
                          items: [
                            const DropdownMenuItem(value: null, child: Text('None — daily spend')),
                            for (final o in c.occasions)
                              DropdownMenuItem(value: o.id, child: Text(o.name)),
                          ],
                          onChanged: (v) => setState(() => _occasion = v),
                        ),
                      ),
              ),
            ],
            const SizedBox(height: 20),
            GradientButton(
              label: amount <= 0
                  ? 'Enter amount'
                  : _income
                  ? 'Add ${money(amount)}'
                  : 'Spend ${money(amount)}',
              icon: _income ? Icons.south_rounded : Icons.north_rounded,
              onTap: amount > 0 ? _save : null,
            ),
          ],
        ),
      ),
    );
  }

  /// Learned one-tap spends ("Tea ₹20"): tap to save instantly.
  Widget _quickAdds() {
    final list = c.quickAdds;
    if (list.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        height: 34,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => QuickAddChip(
            list[i],
            onTap: () {
              Navigator.pop(context);
              quickLog(amount: list[i].amount, note: list[i].note, categoryId: list[i].categoryId);
            },
          ),
        ),
      ),
    );
  }

  /// Which credit card paid (mini cards, swipe sideways).
  Widget _cardPicker() => Obx(() {
    final cards = c.cards.toList();
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: SizedBox(
        height: 92,
        child: ListView(
          scrollDirection: Axis.horizontal,
          children: [
            for (final card in cards)
              Padding(
                padding: const EdgeInsets.only(right: 10),
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _cardId = card.id);
                  },
                  child: AnimatedOpacity(
                    duration: 200.ms,
                    opacity: _cardId == card.id ? 1 : 0.4,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(9),
                        border: Border.all(
                          color: _cardId == card.id ? AppColors.primary : Colors.transparent,
                          width: 1.5,
                        ),
                      ),
                      child: CreditCardView(
                        bank: card.bank,
                        last4: card.last4,
                        network: card.network,
                        width: 130,
                      ),
                    ),
                  ),
                ),
              ),
            GestureDetector(
              onTap: () async {
                final id = await showCardSheet(context);
                if (id != null) setState(() => _cardId = id);
              },
              child: Container(
                width: 130,
                margin: const EdgeInsets.symmetric(vertical: 2),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white24),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(Icons.add_card_rounded, color: AppColors.muted),
                    const SizedBox(height: 4),
                    Text(
                      cards.isEmpty ? 'Add a credit card' : 'Add card',
                      style: const TextStyle(fontSize: 10, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  });

  /// Expense | Income segmented switch with a sliding white thumb.
  Widget _typeSwitch() {
    Widget seg(String label, bool income) => Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          if (_income == income) return;
          HapticFeedback.selectionClick();
          setState(() => _income = income);
        },
        child: Center(
          child: AnimatedDefaultTextStyle(
            duration: 200.ms,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 12,
              color: _income == income ? AppColors.onPrimary : AppColors.muted,
            ),
            child: Text(label),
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
            duration: 260.ms,
            curve: Curves.easeOutCubic,
            alignment: _income ? Alignment.centerRight : Alignment.centerLeft,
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
          Row(children: [seg('Expense', false), seg('Income', true)]),
        ],
      ),
    );
  }

  List<Widget> _incomeFields() => [
    Center(
      child: Text(
        'Available now ${money(c.availableThisMonth)}',
        style: const TextStyle(color: AppColors.muted, fontSize: 11),
      ),
    ),
    const SizedBox(height: 18),
    Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final src in incomeSources)
          GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _source = src.$1);
            },
            child: AnimatedContainer(
              duration: 200.ms,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              decoration: BoxDecoration(
                color: _source == src.$1 ? AppColors.primary : AppColors.surface2,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    src.$3,
                    size: 16,
                    color: _source == src.$1 ? AppColors.onPrimary : AppColors.text,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    src.$2,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: _source == src.$1 ? AppColors.onPrimary : AppColors.text,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
    const SizedBox(height: 16),
  ];

  Widget _toggle(String label, bool on, VoidCallback tap, {bool small = false}) {
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        tap();
      },
      child: AnimatedContainer(
        duration: 200.ms,
        height: small ? 40 : 46,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? AppColors.primary : AppColors.surface2,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: small ? 11 : 13,
            color: on ? AppColors.onPrimary : AppColors.muted,
          ),
        ),
      ),
    );
  }
}

/// "Tea ₹20" chip for one-tap logging.
class QuickAddChip extends StatelessWidget {
  final QuickAdd q;
  final VoidCallback onTap;
  const QuickAddChip(this.q, {super.key, required this.onTap});

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.surface2,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: Colors.white12),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(categoryById(q.categoryId).icon, size: 14, color: AppColors.muted),
          const SizedBox(width: 6),
          Text(q.note, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600)),
          const SizedBox(width: 6),
          Text(money(q.amount), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800)),
        ],
      ),
    ),
  );
}
