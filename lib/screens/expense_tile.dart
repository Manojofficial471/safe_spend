import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/format.dart';
import '../core/icons.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';

/// Shared row layout for expenses and income: icon · title/subtitle · amount.
class _ActivityRow extends StatelessWidget {
  final IconData icon;
  final bool filled;
  final String title;
  final String subtitle;
  final String amount;
  final String? tag;
  const _ActivityRow({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.amount,
    this.filled = false,
    this.tag,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          IconBadge(icon, filled: filled),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.muted, fontSize: 10),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(amount, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              if (tag != null) ...[
                const SizedBox(height: 3),
                Text(tag!, style: const TextStyle(color: AppColors.muted, fontSize: 9)),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

Widget _swipeBackground() => Container(
  alignment: Alignment.centerRight,
  padding: const EdgeInsets.only(right: 24),
  margin: const EdgeInsets.only(bottom: 8),
  decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(18)),
  child: const Icon(Icons.delete_outline_rounded, color: AppColors.text),
);

/// Swipe left to delete (with undo). Shows the work-hours price tag.
class ExpenseTile extends StatelessWidget {
  final Expense e;
  const ExpenseTile(this.e, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    final hrs = c.workHours(e.amount);
    final occasion = c.occasions.firstWhereOrNull((o) => o.id == e.occasionId);
    return Dismissible(
      key: ValueKey(e.id),
      direction: DismissDirection.endToStart,
      background: _swipeBackground(),
      onDismissed: (_) {
        c.deleteExpense(e);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Deleted ${money(e.amount)}'),
              action: SnackBarAction(label: 'UNDO', onPressed: () => c.restoreExpense(e)),
            ),
          );
      },
      child: _ActivityRow(
        icon: e.category.icon,
        title: e.title,
        subtitle: [
          relativeDay(e.date),
          e.payMode.toUpperCase(),
          if (occasion != null) occasion.name,
          if (e.isWant) 'Want',
          if (e.regret == 0) 'Regret',
          if (e.regret == 1) 'Worth it',
        ].join(' · '),
        amount: '− ${money(e.amount)}',
        tag: hrs > 0 ? hoursLabel(hrs).replaceAll(' of work', '') : null,
      ),
    );
  }
}

class IncomeTile extends StatelessWidget {
  final Income i;
  const IncomeTile(this.i, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    final src = incomeSourceById(i.source);
    return Dismissible(
      key: ValueKey(i.id),
      direction: DismissDirection.endToStart,
      background: _swipeBackground(),
      onDismissed: (_) {
        c.deleteIncome(i);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Deleted ${money(i.amount)} income'),
              action: SnackBarAction(label: 'UNDO', onPressed: () => c.restoreIncome(i)),
            ),
          );
      },
      child: _ActivityRow(
        icon: src.$3,
        filled: true,
        title: i.note.isNotEmpty ? i.note : src.$2,
        subtitle: '${relativeDay(i.date)} · Income',
        amount: '+ ${money(i.amount)}',
      ),
    );
  }
}

/// Expenses and income merged, newest first.
List<Object> activityOf(AppController c) =>
    <Object>[...c.expenses, ...c.incomes]..sort((a, b) => _date(b).compareTo(_date(a)));

DateTime _date(Object o) => o is Expense ? o.date : (o as Income).date;

Widget activityTile(Object o) => o is Expense ? ExpenseTile(o) : IncomeTile(o as Income);

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Activity')),
      body: Obx(() {
        final all = activityOf(c);
        if (all.isEmpty) {
          return const EmptyState(
            icon: Icons.receipt_long_rounded,
            title: 'Nothing yet',
            subtitle: 'Your expenses and income will show up here.',
          );
        }
        final groups = <DateTime, List<Object>>{};
        for (final o in all) {
          groups.putIfAbsent(dayStart(_date(o)), () => []).add(o);
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
          children: [
            for (final g in groups.entries) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        relativeDay(g.key).split(',').first,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                    Text(
                      'Spent ${money(g.value.whereType<Expense>().fold(0.0, (a, e) => a + e.amount))}',
                      style: const TextStyle(color: AppColors.muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
              for (final o in g.value) activityTile(o),
            ],
          ],
        );
      }),
    );
  }
}
