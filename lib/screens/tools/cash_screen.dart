import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../../controllers/app_controller.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';

/// Count the notes in your wallet to know exactly how much cash you hold.
class CashScreen extends StatelessWidget {
  const CashScreen({super.key});

  static const _noteColors = {
    500: Color(0xFFBDBDBD),
    200: Color(0xFFE0E0E0),
    100: Color(0xFFA6A6A6),
    50: Color(0xFFD0D0D0),
    20: Color(0xFF9A9A9A),
    10: Color(0xFF7A7A7A),
  };

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cash wallet'),
        actions: [
          TextButton(
            onPressed: () {
              for (final d in AppController.denominations) {
                c.setCash(d, 0);
              }
            },
            child: const Text('Reset'),
          ),
        ],
      ),
      body: Obx(
        () => ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
          children: [
            GlassCard(
              gradient: LinearGradient(
                colors: [AppColors.good.withValues(alpha: 0.35), AppColors.surface],
              ),
              child: Column(
                children: [
                  const Text('Cash in hand', style: TextStyle(color: AppColors.muted)),
                  AnimatedMoney(
                    c.cashTotal.toDouble(),
                    style: const TextStyle(fontSize: 38, fontWeight: FontWeight.w900),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            for (final d in AppController.denominations) _row(c, d),
          ],
        ),
      ),
    );
  }

  Widget _row(AppController c, int d) {
    final count = c.cashNotes[d] ?? 0;
    final isCoin = d < 10;
    final color = _noteColors[d] ?? const Color(0xFFFFFFFF);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: GlassCard(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Container(
              width: isCoin ? 44 : 66,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.25),
                shape: isCoin ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: isCoin ? null : BorderRadius.circular(8),
                border: Border.all(color: color, width: 1.5),
              ),
              child: Text('₹$d', style: const TextStyle(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: AnimatedSwitcher(
                duration: 200.ms,
                transitionBuilder: (w, a) => ScaleTransition(scale: a, child: w),
                child: Text(
                  '= ₹${d * count}',
                  key: ValueKey(count),
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
            ),
            _btn(Icons.remove_rounded, () => c.setCash(d, count - 1)),
            SizedBox(
              width: 40,
              child: Text(
                '$count',
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
              ),
            ),
            _btn(Icons.add_rounded, () => c.setCash(d, count + 1)),
          ],
        ),
      ),
    );
  }

  Widget _btn(IconData icon, VoidCallback onTap) => Pressable(
    onTap: () {
      HapticFeedback.lightImpact();
      onTap();
    },
    child: Container(
      width: 38,
      height: 38,
      decoration: BoxDecoration(color: AppColors.surface2, borderRadius: BorderRadius.circular(12)),
      child: Icon(icon, size: 20),
    ),
  );
}
