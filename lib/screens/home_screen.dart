import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/coin_jar.dart';
import '../core/format.dart';
import '../core/icons.dart';
import '../core/kaasu_logo.dart';
import '../core/reminders.dart' show shortDate;
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import 'add_expense_sheet.dart';
import 'expense_tile.dart';
import 'more_screen.dart';
import 'scan_pay_screen.dart';
import 'tools/bills_screen.dart';
import 'tools/cards_screen.dart';
import 'update_sheet.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return SafeArea(
      bottom: false,
      child: Obx(() {
        c.now.value; // rebuild on tick
        c.expenses.length;
        c.incomes.length;
        final recent = activityOf(c).take(6).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
          children: [
            _header(c),
            const SizedBox(height: 20),
            const UpdateBanner(),
            _JarHero(c),
            const SizedBox(height: 12),
            _quickActions(context),
            ..._quickAdds(c),
            const SizedBox(height: 12),
            _todayStrip(c),
            ..._checkin(context, c),
            const SizedBox(height: 12),
            _paceNote(c),
            ..._billCards(context, c),
            ..._cardDues(context, c),
            ..._regretCards(c),
            ..._wishCards(c),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Recent activity',
              action: recent.isEmpty ? null : 'See all',
              onAction: () => Get.to(() => const HistoryScreen()),
            ),
            if (recent.isEmpty)
              const EmptyState(
                icon: Icons.receipt_long_rounded,
                title: 'No activity yet',
                subtitle: 'Log a spend or an income to see it here.',
              )
            else
              for (final o in recent) activityTile(o),
          ],
        );
      }),
    );
  }

  Widget _header(AppController c) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const KaasuLogo(),
          const Spacer(),
          Pressable(
            onTap: () => Get.to(() => const SettingsScreen()),
            child: const IconBadge(Icons.person_outline_rounded, size: 42),
          ),
        ],
      ),
      const SizedBox(height: 18),
      _greeting(c),
    ],
  );

  Widget _greeting(AppController c) => Row(
    children: [
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              greeting(),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.muted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              c.userName.value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.6,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _quickActions(BuildContext context) => Row(
    children: [
      Expanded(
        child: _QuickAction(
          icon: Icons.north_east_rounded,
          label: 'Spend',
          primary: true,
          onTap: () => showAddExpense(context),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _QuickAction(
          icon: Icons.south_west_rounded,
          label: 'Income',
          onTap: () => showAddExpense(context, income: true),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _QuickAction(
          icon: Icons.qr_code_scanner_rounded,
          label: 'Scan & Pay',
          onTap: () => Get.to(() => const ScanPayScreen()),
        ),
      ),
    ],
  );

  Widget _todayStrip(AppController c) {
    final monthHours = c.workHours(c.spentThisMonth);
    Widget cell(IconData icon, String value, String label) => Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 18, color: AppColors.muted),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: AppColors.muted, fontSize: 9),
          ),
        ],
      ),
    );
    Widget divider() => Container(
      width: 1,
      height: 52,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      color: AppColors.border,
    );
    return GlassCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          cell(Icons.today_rounded, money(c.spentToday), 'Spent today'),
          divider(),
          cell(
            Icons.local_fire_department_outlined,
            '${c.loggingStreakDays} day${c.loggingStreakDays == 1 ? '' : 's'}',
            'Logged in a row',
          ),
          divider(),
          cell(
            Icons.schedule_rounded,
            monthHours > 0 ? '${monthHours.round()} hrs' : '—',
            'Worked to pay',
          ),
        ],
      ),
    );
  }

  /// Learned one-tap spends: "Tea ₹20".
  List<Widget> _quickAdds(AppController c) {
    final list = c.quickAdds;
    if (list.isEmpty) return const [];
    return [
      const SizedBox(height: 12),
      SizedBox(
        height: 34,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          itemCount: list.length + 1,
          separatorBuilder: (_, _) => const SizedBox(width: 8),
          itemBuilder: (_, i) => i == 0
              ? const Padding(
                  padding: EdgeInsets.only(right: 2),
                  child: Center(
                    child: Text(
                      'ONE TAP',
                      style: TextStyle(
                        color: AppColors.muted,
                        fontSize: 8,
                        letterSpacing: 1.4,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                )
              : QuickAddChip(
                  list[i - 1],
                  onTap: () => quickLog(
                    amount: list[i - 1].amount,
                    note: list[i - 1].note,
                    categoryId: list[i - 1].categoryId,
                  ),
                ),
        ),
      ),
    ];
  }

  /// Evening check-in card when nothing is logged today.
  List<Widget> _checkin(BuildContext context, AppController c) {
    if (c.now.value.hour < 18 || c.loggedToday) return const [];
    return [
      const SizedBox(height: 12),
      GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                IconBadge(Icons.nightlight_outlined, size: 38),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Spent anything today?',
                        style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                      ),
                      Text(
                        'Log it now or keep your streak with one tap.',
                        style: TextStyle(color: AppColors.muted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => c.markNothingSpent(),
                    child: const Text('Nothing spent'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () => showAddExpense(context),
                    child: const Text('Add expense'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ];
  }

  /// Credit card bills due within 10 days (or overdue).
  List<Widget> _cardDues(BuildContext context, AppController c) {
    c.cards.length;
    c.cardPayments.length;
    final due = [
      for (final k in c.cards)
        if (c.statusOf(k) case final s
            when !s.paid && s.dueDate.difference(dayStart(c.now.value)).inDays <= 10)
          (k, s),
    ];
    if (due.isEmpty) return const [];
    return [
      const SizedBox(height: 24),
      SectionHeader(
        title: 'Card bills',
        action: 'See all',
        onAction: () => Get.to(() => const CardsScreen()),
      ),
      for (final (k, s) in due)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassCard(
            padding: const EdgeInsets.all(12),
            onTap: () => Get.to(() => CardDetailScreen(cardId: k.id)),
            child: Row(
              children: [
                IconBadge(Icons.credit_card_rounded, size: 40, filled: s.overdue),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(k.label, style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                        '${s.overdue ? 'Overdue since' : 'Due'} ${shortDate(s.dueDate)} · min ${money(s.minDue)}',
                        style: const TextStyle(color: AppColors.muted, fontSize: 10),
                      ),
                    ],
                  ),
                ),
                Text(money(s.billed), style: const TextStyle(fontWeight: FontWeight.w800)),
                const SizedBox(width: 10),
                GestureDetector(
                  onTap: () => showPayCardSheet(context, k),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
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
          ),
        ),
    ];
  }

  Widget _paceNote(AppController c) {
    final proj = c.projectedSavings;
    final good = proj >= 0;
    return GlassCard(
      padding: const EdgeInsets.all(14),
      child: Row(
        children: [
          Icon(
            good ? Icons.trending_up_rounded : Icons.trending_down_rounded,
            color: AppColors.text,
            size: 22,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: const TextStyle(color: AppColors.muted, fontSize: 11, height: 1.35),
                children: [
                  TextSpan(
                    text: good
                        ? 'At this pace you\'ll save '
                        : 'At this pace you\'ll overspend by ',
                  ),
                  TextSpan(
                    text: money(proj.abs()),
                    style: const TextStyle(color: AppColors.text, fontWeight: FontWeight.w800),
                  ),
                  const TextSpan(text: ' this month.'),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Bills overdue or due within the next 10 days.
  List<Widget> _billCards(BuildContext context, AppController c) {
    c.bills.length;
    final soon = c.upcomingBills.where((b) => b.daysUntil(c.now.value) <= 10).take(3).toList();
    final header = SectionHeader(
      title: 'Bills & EMIs',
      action: c.bills.isEmpty ? null : 'See all',
      onAction: () => Get.to(() => const BillsScreen()),
    );
    if (c.bills.isEmpty) {
      return [
        const SizedBox(height: 24),
        header,
        GlassCard(
          padding: const EdgeInsets.all(14),
          onTap: () => showBillSheet(context),
          child: const Row(
            children: [
              IconBadge(Icons.notifications_none_rounded),
              SizedBox(width: 12),
              Expanded(
                child: Text(
                  'Add rent, recharges or EMIs and get reminded before they\'re due.',
                  style: TextStyle(color: AppColors.muted, fontSize: 11, height: 1.35),
                ),
              ),
              Icon(Icons.add_rounded),
            ],
          ),
        ),
      ];
    }
    final total = c.billsDueThisMonthTotal;
    return [
      const SizedBox(height: 24),
      header,
      if (soon.isEmpty)
        GlassCard(
          padding: const EdgeInsets.all(14),
          onTap: () => Get.to(() => const BillsScreen()),
          child: Row(
            children: [
              const IconBadge(Icons.event_available_outlined),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  total > 0
                      ? 'Nothing due in the next 10 days · ${money(total)} left this month'
                      : 'All bills for this month are paid',
                  style: const TextStyle(color: AppColors.muted, fontSize: 11),
                ),
              ),
            ],
          ),
        )
      else
        for (final b in soon) BillTile(b, compact: true),
    ];
  }

  List<Widget> _regretCards(AppController c) {
    final list = c.pendingRegretChecks;
    if (list.isEmpty) return const [];
    return [
      const SizedBox(height: 24),
      const SectionHeader(title: 'Quick check'),
      for (final e in list) _RegretCard(e),
    ];
  }

  List<Widget> _wishCards(AppController c) {
    final ready = c.readyWishes;
    if (ready.isEmpty) return const [];
    return [
      const SizedBox(height: 24),
      const SectionHeader(title: 'Cool-off finished'),
      for (final w in ready)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: GlassCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Do you still want "${w.name}"?',
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 4),
                Text(
                  '${money(w.price)} · ${hoursLabel(c.workHours(w.price))}',
                  style: const TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => c.resolveWish(w, bought: true),
                        child: const Text('Bought it'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FilledButton(
                        onPressed: () => c.resolveWish(w, bought: false),
                        child: Text('Skip & save ${money(w.price)}'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
    ];
  }
}

/// Coin jar + the month's available coins and today's safe limit.
class _JarHero extends StatelessWidget {
  final AppController c;
  const _JarHero(this.c);

  @override
  Widget build(BuildContext context) {
    final moneyIn = c.moneyInThisMonth;
    final available = c.availableThisMonth;
    final fill = moneyIn <= 0 ? 0.0 : (available / moneyIn).clamp(0.0, 1.0);
    final left = c.leftToday;
    final over = left < 0;
    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          SizedBox(
            key: KaasuLogo.jarKey,
            width: 104,
            height: 140,
            child: CoinJar(progress: fill, seed: 3),
          ),
          const SizedBox(width: 20),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'AVAILABLE COINS',
                  style: TextStyle(
                    fontSize: 9,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                  ),
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: AnimatedMoney(
                    available,
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                      letterSpacing: -0.8,
                    ),
                  ),
                ),
                Text(
                  'of ${money(moneyIn)} this month',
                  style: const TextStyle(color: AppColors.muted, fontSize: 10),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Text(
                      over ? 'Over today by' : 'Safe today',
                      style: const TextStyle(color: AppColors.muted, fontSize: 10),
                    ),
                    const Spacer(),
                    Text(
                      money(left.abs()),
                      style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: c.leftRatio),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => LinearProgressIndicator(
                      value: v,
                      minHeight: 6,
                      backgroundColor: Colors.white10,
                      color: AppColors.text,
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  'Tomorrow ${money(c.tomorrowLimit)} · ${c.daysLeftInclToday} days left',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontSize: 9),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final bool primary;
  final VoidCallback onTap;
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
    this.primary = false,
  });

  @override
  Widget build(BuildContext context) {
    final fg = primary ? AppColors.onPrimary : AppColors.text;
    return Pressable(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: primary ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: primary ? AppColors.primary : AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: fg, size: 22),
            const SizedBox(height: 14),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _RegretCard extends StatelessWidget {
  final Expense e;
  const _RegretCard(this.e);

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            IconBadge(e.category.icon),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Was "${e.title}" worth ${money(e.amount)}?',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    relativeDay(e.date),
                    style: const TextStyle(color: AppColors.muted, fontSize: 10),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: () => c.answerRegret(e, true),
              icon: const Icon(Icons.thumb_up_outlined),
            ),
            IconButton(
              onPressed: () => c.answerRegret(e, false),
              icon: const Icon(Icons.thumb_down_outlined),
            ),
          ],
        ),
      ),
    );
  }
}
