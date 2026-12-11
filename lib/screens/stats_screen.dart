import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../controllers/app_controller.dart';
import '../core/format.dart';
import '../core/icons.dart';
import '../core/theme.dart';
import '../core/widgets.dart';

class StatsScreen extends StatelessWidget {
  const StatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return SafeArea(
      bottom: false,
      child: Obx(() {
        c.now.value;
        c.expenses.length;
        c.incomes.length;
        final cats = c.categoryTotalsThisMonth();
        final spent = c.totalSpentThisMonth;
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 130),
          children: [
            const Text(
              'Stats',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: -0.6),
            ),
            const SizedBox(height: 2),
            Text(
              DateFormat('MMMM yyyy').format(c.now.value),
              style: const TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 20),
            _Overview(c),
            const SizedBox(height: 24),
            const SectionHeader(title: 'Daily spending'),
            _DailyChart(c),
            const SizedBox(height: 24),
            const SectionHeader(title: 'Where it went'),
            if (cats.isEmpty)
              const GlassCard(
                child: EmptyState(
                  icon: Icons.donut_large_rounded,
                  title: 'No spends this month',
                  subtitle: 'Your categories will show up here.',
                ),
              )
            else
              GlassCard(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                child: Column(
                  children: [
                    for (final e in cats.entries)
                      _BarRow(icon: e.key.icon, label: e.key.name, value: e.value, total: spent),
                  ],
                ),
              ),
            if (spent > 0) ...[
              const SizedBox(height: 24),
              const SectionHeader(title: 'Needs vs wants'),
              _needsWants(c),
              const SizedBox(height: 24),
              const SectionHeader(title: 'How you paid'),
              _payModes(c, spent),
            ],
            const SizedBox(height: 24),
            const SectionHeader(title: 'Highlights'),
            _highlights(c),
            const SizedBox(height: 24),
            const SectionHeader(title: 'Regret report'),
            _regret(c),
          ],
        );
      }),
    );
  }

  Widget _needsWants(AppController c) {
    final needs = c.needsThisMonth, wants = c.wantsThisMonth;
    final total = needs + wants;
    final r = total <= 0 ? 0.0 : needs / total;
    return GlassCard(
      child: Column(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: SizedBox(
              height: 12,
              child: Row(
                children: [
                  Expanded(
                    flex: (r * 1000).round(),
                    child: Container(color: AppColors.text),
                  ),
                  Expanded(
                    flex: ((1 - r) * 1000).round(),
                    child: Container(color: Colors.white.withValues(alpha: 0.22)),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _legend(AppColors.text, 'Needs', needs, r)),
              Expanded(child: _legend(Colors.white.withValues(alpha: 0.22), 'Wants', wants, 1 - r)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _legend(Color color, String label, double value, double share) => Row(
    children: [
      Container(
        width: 10,
        height: 10,
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3)),
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(money(value), style: const TextStyle(fontWeight: FontWeight.w800)),
            Text(
              '$label · ${(share * 100).round()}%',
              style: const TextStyle(color: AppColors.muted, fontSize: 10),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _payModes(AppController c, double spent) {
    final m = c.payModeTotalsThisMonth();
    const meta = {
      'upi': (Icons.qr_code_2_rounded, 'UPI'),
      'cash': (Icons.payments_outlined, 'Cash'),
      'card': (Icons.credit_card_rounded, 'Card'),
    };
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
      child: Column(
        children: [
          for (final k in meta.keys)
            _BarRow(icon: meta[k]!.$1, label: meta[k]!.$2, value: m[k] ?? 0, total: spent),
        ],
      ),
    );
  }

  Widget _highlights(AppController c) {
    final big = c.biggestThisMonth;
    Widget tile(IconData icon, String value, String label) => Expanded(
      child: GlassCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 20, color: AppColors.muted),
            const SizedBox(height: 12),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(color: AppColors.muted, fontSize: 10),
            ),
          ],
        ),
      ),
    );
    return Column(
      children: [
        Row(
          children: [
            tile(Icons.calendar_today_outlined, money(c.avgPerDayThisMonth), 'Average per day'),
            const SizedBox(width: 10),
            tile(
              Icons.arrow_upward_rounded,
              big == null ? '—' : money(big.amount),
              big == null ? 'Biggest spend' : 'Biggest · ${big.title}',
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            tile(
              Icons.schedule_rounded,
              '${c.workHours(c.spentThisMonth).round()} hrs',
              'Of work spent',
            ),
            const SizedBox(width: 10),
            tile(Icons.pause_circle_outline_rounded, money(c.savedBySkipping), 'Saved by waiting'),
          ],
        ),
      ],
    );
  }

  Widget _regret(AppController c) {
    final regret = c.regretTotalThisMonth;
    final worth = c.worthItTotalThisMonth;
    final top = c.topRegretCategory;
    if (regret == 0 && worth == 0) {
      return const GlassCard(
        child: Text(
          'A day after a bigger "want" purchase we ask if it was worth it. Your answers show up here.',
          style: TextStyle(color: AppColors.muted, height: 1.4),
        ),
      );
    }
    final ratio = regret / (regret + worth);
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: _legend(AppColors.text, 'Worth it', worth, 1 - ratio)),
              Expanded(
                child: _legend(Colors.white.withValues(alpha: 0.22), 'Regretted', regret, ratio),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: 1 - ratio,
              minHeight: 10,
              backgroundColor: Colors.white.withValues(alpha: 0.22),
              color: AppColors.text,
            ),
          ),
          if (top != null) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                Icon(top.icon, size: 18, color: AppColors.muted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'You regret ${top.name} the most. Try the wait list next time.',
                    style: const TextStyle(color: AppColors.muted, height: 1.4),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Month total, change vs last month, budget used and money in / out / left.
class _Overview extends StatelessWidget {
  final AppController c;
  const _Overview(this.c);

  @override
  Widget build(BuildContext context) {
    final spent = c.totalSpentThisMonth;
    final last = c.totalSpentLastMonth;
    final budget = c.monthlyBudget.value;
    final used = budget <= 0 ? 0.0 : (c.spentThisMonth / budget).clamp(0.0, 1.0);
    final change = last <= 0 ? null : (spent - last) / last;
    return GlassCard(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'SPENT THIS MONTH',
                  style: TextStyle(
                    fontSize: 9,
                    letterSpacing: 1.6,
                    fontWeight: FontWeight.w700,
                    color: AppColors.muted,
                  ),
                ),
              ),
              if (change != null)
                Pill(
                  '${(change.abs() * 100).round()}% vs last month',
                  color: AppColors.text,
                  icon: change > 0 ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                ),
            ],
          ),
          const SizedBox(height: 6),
          AnimatedMoney(
            spent,
            style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900, letterSpacing: -1),
          ),
          const SizedBox(height: 14),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: used),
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
            '${(used * 100).round()}% of ${money(budget)} monthly budget used',
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
          const SizedBox(height: 16),
          Container(height: 1, color: AppColors.border),
          const SizedBox(height: 16),
          Row(
            children: [
              _cell(Icons.south_west_rounded, money(c.moneyInThisMonth), 'Money in'),
              _cell(Icons.north_east_rounded, money(spent), 'Money out'),
              _cell(Icons.savings_outlined, money(c.availableThisMonth), 'Left'),
            ],
          ),
        ],
      ),
    );
  }

  Widget _cell(IconData icon, String value, String label) => Expanded(
    child: Row(
      children: [
        Icon(icon, size: 16, color: AppColors.muted),
        const SizedBox(width: 6),
        Expanded(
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
        ),
      ],
    ),
  );
}

/// One bar per day of this month; today is solid white, a dashed line marks
/// the daily average.
class _DailyChart extends StatelessWidget {
  final AppController c;
  const _DailyChart(this.c);

  @override
  Widget build(BuildContext context) {
    final days = c.dailyThisMonth();
    final avg = c.avgPerDayThisMonth;
    final maxY = [...days, avg, 1.0].reduce((a, b) => a > b ? a : b) * 1.2;
    final barW = days.length > 20 ? 5.0 : 8.0;
    return GlassCard(
      padding: const EdgeInsets.fromLTRB(12, 18, 12, 8),
      child: SizedBox(
        height: 170,
        child: BarChart(
          BarChartData(
            maxY: maxY,
            alignment: BarChartAlignment.spaceBetween,
            gridData: const FlGridData(show: false),
            borderData: FlBorderData(show: false),
            extraLinesData: ExtraLinesData(
              horizontalLines: [
                if (avg > 0)
                  HorizontalLine(
                    y: avg,
                    color: Colors.white38,
                    strokeWidth: 1,
                    dashArray: [4, 4],
                    label: HorizontalLineLabel(
                      show: true,
                      alignment: Alignment.topRight,
                      style: const TextStyle(color: AppColors.muted, fontSize: 9),
                      labelResolver: (_) => 'avg ${money(avg)}',
                    ),
                  ),
              ],
            ),
            titlesData: FlTitlesData(
              leftTitles: const AxisTitles(),
              rightTitles: const AxisTitles(),
              topTitles: const AxisTitles(),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 22,
                  getTitlesWidget: (v, _) {
                    final d = v.toInt() + 1;
                    final show = d == 1 || d == days.length || d % 5 == 0;
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        show ? '$d' : '',
                        style: const TextStyle(color: AppColors.muted, fontSize: 9),
                      ),
                    );
                  },
                ),
              ),
            ),
            barTouchData: BarTouchData(
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AppColors.surface2,
                getTooltipItem: (g, _, r, _) => BarTooltipItem(
                  '${g.x + 1} ${DateFormat('MMM').format(c.now.value)}\n${money(r.toY)}',
                  const TextStyle(fontWeight: FontWeight.w700, fontSize: 10),
                ),
              ),
            ),
            barGroups: [
              for (var i = 0; i < days.length; i++)
                BarChartGroupData(
                  x: i,
                  barRods: [
                    BarChartRodData(
                      toY: days[i],
                      width: barW,
                      borderRadius: BorderRadius.circular(3),
                      color: i == days.length - 1
                          ? AppColors.text
                          : Colors.white.withValues(alpha: 0.35),
                    ),
                  ],
                ),
            ],
          ),
          duration: const Duration(milliseconds: 600),
          curve: Curves.easeOutCubic,
        ),
      ),
    );
  }
}

class _BarRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final double value, total;
  const _BarRow({
    required this.icon,
    required this.label,
    required this.value,
    required this.total,
  });

  @override
  Widget build(BuildContext context) {
    final share = total <= 0 ? 0.0 : (value / total).clamp(0.0, 1.0);
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Row(
        children: [
          IconBadge(icon, size: 38),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
                    ),
                    Text(money(value), style: const TextStyle(fontWeight: FontWeight.w800)),
                    SizedBox(
                      width: 44,
                      child: Text(
                        '${(share * 100).round()}%',
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: AppColors.muted, fontSize: 10),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(3),
                  child: LinearProgressIndicator(
                    value: share,
                    minHeight: 4,
                    backgroundColor: Colors.white10,
                    color: AppColors.text,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
