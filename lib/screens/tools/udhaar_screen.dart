import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:share_plus/share_plus.dart';

import '../../controllers/app_controller.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';

/// Who owes you, and whom you owe.
class UdhaarScreen extends StatelessWidget {
  const UdhaarScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Get.find<AppController>();
    return Scaffold(
      appBar: AppBar(title: const Text('Udhaar')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _add(context),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add entry'),
      ),
      body: Obx(() {
        final open = c.udhaar.where((u) => !u.settled).toList();
        final settled = c.udhaar.where((u) => u.settled).toList();
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 100),
          children: [
            Row(
              children: [
                Expanded(child: _total('They owe you', c.owedToMe, AppColors.good)),
                const SizedBox(width: 10),
                Expanded(child: _total('You owe', c.iOweTotal, AppColors.bad)),
              ],
            ),
            if (open.isEmpty && settled.isEmpty)
              const EmptyState(
                icon: Icons.handshake_outlined,
                title: 'All clear',
                subtitle: 'No one owes anyone. Nice!',
              ),
            if (open.isNotEmpty) const SectionTitle('Open'),
            for (final u in open) _tile(c, u),
            if (settled.isNotEmpty) const SectionTitle('Settled'),
            for (final u in settled) Opacity(opacity: 0.5, child: _tile(c, u)),
          ],
        );
      }),
    );
  }

  Widget _total(String label, double v, Color color) => GlassCard(
    gradient: LinearGradient(colors: [color.withValues(alpha: 0.25), AppColors.surface]),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(color: AppColors.muted)),
        AnimatedMoney(
          v,
          style: TextStyle(fontSize: 22, fontWeight: FontWeight.w900, color: color),
        ),
      ],
    ),
  );

  Widget _tile(AppController c, Udhaar u) {
    final color = u.iOwe ? AppColors.bad : AppColors.good;
    return Dismissible(
      key: ValueKey(u.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) => c.deleteUdhaar(u),
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        child: const Icon(Icons.delete_rounded, color: AppColors.bad),
      ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: GlassCard(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: color.withValues(alpha: 0.2),
                child: Text(
                  u.person.characters.first.toUpperCase(),
                  style: TextStyle(color: color, fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(u.person, style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(
                      [u.iOwe ? 'You owe' : 'Owes you', if (u.note.isNotEmpty) u.note].join(' · '),
                      style: const TextStyle(color: AppColors.muted, fontSize: 10),
                    ),
                  ],
                ),
              ),
              Text(
                money(u.amount),
                style: TextStyle(color: color, fontWeight: FontWeight.w800, fontSize: 14),
              ),
              if (!u.settled)
                PopupMenuButton<String>(
                  color: AppColors.surface2,
                  onSelected: (v) {
                    if (v == 'settle') c.settleUdhaar(u);
                    if (v == 'remind') {
                      SharePlus.instance.share(
                        ShareParams(
                          text:
                              'Hi ${u.person}! Gentle reminder about ${money(u.amount)}'
                              '${u.note.isNotEmpty ? ' for ${u.note}' : ''}. Thanks!',
                        ),
                      );
                    }
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: 'settle', child: Text('Mark settled')),
                    if (!u.iOwe) const PopupMenuItem(value: 'remind', child: Text('Send reminder')),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _add(BuildContext context) async {
    final person = TextEditingController();
    final amount = TextEditingController();
    final note = TextEditingController();
    var iOwe = false;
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
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('They owe me')),
                  ButtonSegment(value: true, label: Text('I owe them')),
                ],
                selected: {iOwe},
                onSelectionChanged: (s) => set(() => iOwe = s.first),
              ),
              const SizedBox(height: 14),
              TextField(
                controller: person,
                autofocus: true,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(labelText: 'Person'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amount,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(labelText: 'Amount', prefixText: '₹ '),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: note,
                decoration: const InputDecoration(labelText: 'Note'),
              ),
              const SizedBox(height: 20),
              GradientButton(
                label: 'Save',
                onTap: () {
                  final a = double.tryParse(amount.text) ?? 0;
                  if (person.text.trim().isEmpty || a <= 0) return;
                  Get.find<AppController>().addUdhaar(
                    person.text.trim(),
                    a,
                    iOwe,
                    note.text.trim(),
                  );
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
