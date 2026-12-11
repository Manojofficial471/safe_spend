import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../controllers/app_controller.dart';
import '../../core/format.dart';
import '../../core/icons.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';

/// "Should I buy it?" — impulse buys wait 48 hours before you decide.
class WishlistScreen extends StatelessWidget {
  const WishlistScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Wait list ⏸️')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('I want to buy…'),
      ),
      body: Obx(() {
        c.now.value;
        final waiting = c.wishlist.where((w) => w.status == 'waiting').toList();
        final done = c.wishlist.where((w) => w.status != 'waiting').toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
          children: [
            GlassCard(
              gradient: LinearGradient(colors: [AppColors.surface2, AppColors.surface]),
              child: Row(
                children: [
                  const Icon(Icons.shield_outlined, size: 34),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Saved by not buying', style: TextStyle(color: AppColors.muted)),
                        AnimatedMoney(
                          c.savedBySkipping,
                          style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w900),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add anything you feel like buying on impulse. After 48 hours we ask if you still want it. Most of the time… you won\'t.',
              style: TextStyle(color: AppColors.muted, height: 1.4),
            ),
            if (waiting.isEmpty && done.isEmpty)
              const EmptyState(
                icon: Icons.shopping_bag_outlined,
                title: 'Nothing waiting',
                subtitle: 'Tempted by something? Add it here.',
              ),
            if (waiting.isNotEmpty) const SectionTitle('Cooling off'),
            for (final w in waiting) _WishTile(w),
            if (done.isNotEmpty) const SectionTitle('History'),
            for (final w in done)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: IconBadge(
                  w.status == 'skipped' ? Icons.shield_outlined : Icons.shopping_bag_outlined,
                  size: 40,
                ),
                title: Text(w.name),
                subtitle: Text(w.status == 'skipped' ? 'Skipped — saved!' : 'Bought'),
                trailing: Text(
                  money(w.price),
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: w.status == 'skipped' ? AppColors.good : AppColors.muted,
                  ),
                ),
                onLongPress: () => c.deleteWish(w),
              ),
          ],
        );
      }),
    );
  }

  Future<void> _add(BuildContext context) async {
    final name = TextEditingController();
    final price = TextEditingController();
    final c = Get.find<AppController>();
    await showAppSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) {
          final p = double.tryParse(price.text) ?? 0;
          return Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'What do you want to buy?',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: name,
                  autofocus: true,
                  decoration: const InputDecoration(labelText: 'Item (e.g. AirPods)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: price,
                  onChanged: (_) => set(() {}),
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'Price', prefixText: '₹ '),
                ),
                if (p > 0 && c.hourlyRate > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Text(
                      'That\'s ${hoursLabel(c.workHours(p))}. Sure?',
                      style: const TextStyle(
                        color: AppColors.secondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                const SizedBox(height: 20),
                GradientButton(
                  label: 'Start 48h cool-off',
                  icon: Icons.timer_rounded,
                  onTap: () {
                    if (name.text.trim().isEmpty || p <= 0) return;
                    c.addWish(name.text.trim(), p);
                    Navigator.pop(ctx);
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _WishTile extends StatelessWidget {
  final WishItem w;
  const _WishTile(this.w);

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    final total = WishItem.coolOff.inMinutes;
    final progress = 1 - w.remaining.inMinutes / total;
    final h = w.remaining.inHours, m = w.remaining.inMinutes % 60;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    w.name,
                    style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14),
                  ),
                ),
                Text(money(w.price), style: const TextStyle(fontWeight: FontWeight.w800)),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              w.ready ? 'Cool-off done. Still want it?' : '${h}h ${m}m left to decide',
              style: const TextStyle(color: AppColors.muted, fontSize: 10),
            ),
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress.clamp(0, 1),
                minHeight: 6,
                backgroundColor: Colors.white10,
                color: w.ready ? AppColors.good : AppColors.secondary,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => c.resolveWish(w, bought: true),
                    child: const Text('Bought'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: AppColors.good),
                    onPressed: () => c.resolveWish(w, bought: false),
                    child: const Text("Don't need it"),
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
