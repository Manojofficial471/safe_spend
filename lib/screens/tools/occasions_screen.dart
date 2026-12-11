import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../controllers/app_controller.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Separate budgets (Diwali, wedding, trip) that don't eat your daily limit.
class OccasionsScreen extends StatelessWidget {
  const OccasionsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Occasion budgets')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.onPrimary,
        onPressed: () => _add(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('New occasion'),
      ),
      body: Obx(() {
        c.expenses.length;
        if (c.occasions.isEmpty) {
          return const EmptyState(
            icon: Icons.celebration_outlined,
            title: 'No occasions',
            subtitle:
                'Plan Diwali, a wedding or a trip with its own budget — it won\'t touch your daily limit.',
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
          children: [
            for (final o in c.occasions)
              Builder(
                builder: (_) {
                  final spent = c.occasionSpent(o);
                  final ratio = o.budget <= 0 ? 0.0 : (spent / o.budget).clamp(0, 1).toDouble();
                  final left = o.budget - spent;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: GlassCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              IconBadge(symbolIcon(o.emoji)),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      o.name,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    Text(
                                      '${money(spent)} of ${money(o.budget)}',
                                      style: const TextStyle(color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                              IconButton(
                                onPressed: () => c.deleteOccasion(o),
                                icon: const Icon(
                                  Icons.delete_outline_rounded,
                                  color: AppColors.muted,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: TweenAnimationBuilder<double>(
                              tween: Tween(end: ratio),
                              duration: 1000.ms,
                              curve: Curves.easeOutCubic,
                              builder: (_, v, _) => LinearProgressIndicator(
                                value: v,
                                minHeight: 10,
                                backgroundColor: Colors.white10,
                                color: AppColors.text,
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            left >= 0 ? '${money(left)} left' : 'Over by ${money(-left)}',
                            style: TextStyle(
                              color: left >= 0 ? AppColors.text : AppColors.muted,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            const Text(
              'Tip: when adding an expense, pick the occasion so it stays out of your daily limit.',
              style: TextStyle(color: AppColors.muted, fontSize: 10),
            ),
          ],
        );
      }),
    );
  }

  Future<void> _add(BuildContext context) async {
    final name = TextEditingController();
    final budget = TextEditingController();
    var symbol = occasionSymbols.first;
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
              const Text(
                'New occasion',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final k in occasionSymbols)
                    GestureDetector(
                      onTap: () => set(() => symbol = k),
                      child: IconBadge(symbolIcon(k), filled: symbol == k),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Name (e.g. Diwali 2026)'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: budget,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Budget', prefixText: '₹ '),
              ),
              const SizedBox(height: 20),
              GradientButton(
                label: 'Create',
                onTap: () {
                  final b = double.tryParse(budget.text) ?? 0;
                  if (name.text.trim().isEmpty || b <= 0) return;
                  Get.find<AppController>().addOccasion(name.text.trim(), symbol, b);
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
