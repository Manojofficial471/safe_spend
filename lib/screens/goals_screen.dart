import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/coin_jar.dart';
import '../core/money_animations.dart';
import '../core/format.dart';
import '../core/icons.dart';
import '../core/theme.dart';
import '../core/widgets.dart';
import '../data/models.dart';

class GoalsScreen extends StatefulWidget {
  const GoalsScreen({super.key});

  @override
  State<GoalsScreen> createState() => _GoalsScreenState();
}

class _GoalsScreenState extends State<GoalsScreen> {
  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return SafeArea(
      bottom: false,
      child: Obx(() {
        final total = c.goals.fold(0.0, (a, g) => a + g.saved);
        return CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
              sliver: SliverToBoxAdapter(
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Savings jars',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.6,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${money(total)} saved so far',
                            style: const TextStyle(color: AppColors.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Pressable(
                      onTap: () => _addGoal(context),
                      child: const IconBadge(Icons.add_rounded, size: 46, filled: true),
                    ),
                  ],
                ),
              ),
            ),
            if (c.goals.isEmpty)
              const SliverToBoxAdapter(
                child: EmptyState(
                  icon: Icons.savings_outlined,
                  title: 'No jars yet',
                  subtitle: 'Create a jar for a trip, phone or anything you dream of.',
                ),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 120),
                sliver: SliverGrid.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 14,
                  crossAxisSpacing: 14,
                  childAspectRatio: 0.68,
                  children: [
                    for (final g in c.goals) _JarCard(goal: g, onTap: () => _deposit(context, g)),
                  ],
                ),
              ),
          ],
        );
      }),
    );
  }

  Future<void> _deposit(BuildContext context, Goal g) async {
    final ctrl = TextEditingController();
    final c = Get.find<AppController>();
    final result = await showAppSheet<double>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                IconBadge(symbolIcon(g.emoji)),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    g.name,
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${money(g.saved)} of ${money(g.target)}',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: ctrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              decoration: const InputDecoration(labelText: 'Amount', prefixText: '₹ '),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx, -(double.tryParse(ctrl.text) ?? 0)),
                    child: const Text('Take out'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: GradientButton(
                    label: 'Drop in jar',
                    icon: Icons.savings_rounded,
                    onTap: () => Navigator.pop(ctx, double.tryParse(ctrl.text) ?? 0),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () {
                Navigator.pop(ctx);
                c.deleteGoal(g);
              },
              child: const Text('Delete jar', style: TextStyle(color: AppColors.bad)),
            ),
          ],
        ),
      ),
    );
    if (result == null || result == 0) return;
    final before = g.saved;
    final completed = await c.depositToGoal(g, result);
    HapticFeedback.mediumImpact();
    await showMoneyAnimation(
      income: result > 0,
      amount: result.abs(),
      before: before,
      after: (before + result).clamp(0, double.infinity).toDouble(),
      capacity: g.target,
      title: result > 0 ? 'DROPPED IN ${g.name.toUpperCase()}' : 'TAKEN OUT',
      balanceLabel: 'IN THIS JAR',
    );
    if (completed) {
      Get.snackbar(
        'Goal reached',
        '${g.name} is fully funded.',
        snackPosition: SnackPosition.TOP,
        colorText: AppColors.text,
      );
    }
  }

  Future<void> _addGoal(BuildContext context) async {
    final name = TextEditingController();
    final target = TextEditingController();
    var symbol = goalSymbols.first;
    await showAppSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('New jar', style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in goalSymbols)
                    GestureDetector(
                      onTap: () => set(() => symbol = k),
                      child: IconBadge(symbolIcon(k), filled: symbol == k),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Goal name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: target,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Target amount', prefixText: '₹ '),
              ),
              const SizedBox(height: 20),
              GradientButton(
                label: 'Create jar',
                onTap: () {
                  final t = double.tryParse(target.text) ?? 0;
                  if (name.text.trim().isEmpty || t <= 0) return;
                  Get.find<AppController>().addGoal(name.text.trim(), symbol, t, 0xFFFFFFFF);
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _JarCard extends StatelessWidget {
  final Goal goal;
  final VoidCallback onTap;
  const _JarCard({required this.goal, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: CoinJar(
                progress: goal.progress,
                seed: goal.id.hashCode,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      symbolIcon(goal.emoji),
                      size: 24,
                      color: Colors.white,
                      shadows: const [Shadow(color: Colors.black, blurRadius: 10)],
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${(goal.progress * 100).round()}%',
                      style: const TextStyle(
                        fontWeight: FontWeight.w900,
                        fontSize: 16,
                        shadows: [Shadow(color: Colors.black, blurRadius: 10)],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            goal.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          Text(
            '${money(goal.saved)} / ${money(goal.target)}',
            style: const TextStyle(color: AppColors.muted, fontSize: 10),
          ),
        ],
      ),
    );
  }
}
