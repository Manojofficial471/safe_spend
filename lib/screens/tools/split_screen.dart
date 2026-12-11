import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../controllers/app_controller.dart';
import '../../core/format.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../scan_pay_screen.dart';

/// Data carried inside a split-bill QR (no server — phone to phone).
class SplitPayload {
  final String payer;
  final String note;
  final double share;
  SplitPayload(this.payer, this.note, this.share);

  String encode() => jsonEncode({'t': 'safespend_split', 'p': payer, 'n': note, 'a': share});

  static SplitPayload? tryParse(String raw) {
    try {
      final m = jsonDecode(raw);
      if (m is! Map || m['t'] != 'safespend_split') return null;
      return SplitPayload(m['p'] as String, m['n'] as String? ?? '', (m['a'] as num).toDouble());
    } catch (_) {
      return null;
    }
  }
}

/// Called when a friend's split QR is scanned: "I owe [payer] [share]".
Future<void> importSplit(SplitPayload s) async {
  final c = Get.find<AppController>();
  await c.addUdhaar(s.payer, s.share, true, s.note.isEmpty ? 'Split bill' : 'Split: ${s.note}');
  Get.snackbar(
    'Split added',
    'You owe ${s.payer} ${money(s.share)}',
    snackPosition: SnackPosition.TOP,
    colorText: AppColors.text,
  );
}

class SplitScreen extends StatefulWidget {
  const SplitScreen({super.key});

  @override
  State<SplitScreen> createState() => _SplitScreenState();
}

class _SplitScreenState extends State<SplitScreen> {
  final c = Get.find<AppController>();
  final _total = TextEditingController();
  final _note = TextEditingController();
  final _friend = TextEditingController();
  final _friends = <String>[];
  bool _created = false;

  double get total => double.tryParse(_total.text) ?? 0;
  double get share => _friends.isEmpty ? 0 : total / (_friends.length + 1);

  Future<void> _create() async {
    if (total <= 0 || _friends.isEmpty) return;
    HapticFeedback.mediumImpact();
    // My own share is a normal expense; friends now owe me.
    await c.addExpense(
      amount: share,
      categoryId: 'food',
      note: _note.text.isEmpty ? 'Split bill' : _note.text,
    );
    for (final f in _friends) {
      await c.addUdhaar(
        f,
        share,
        false,
        _note.text.isEmpty ? 'Split bill' : 'Split: ${_note.text}',
      );
    }
    setState(() => _created = true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Split a bill'),
        actions: [
          IconButton(
            tooltip: 'Scan a friend\'s split QR',
            onPressed: () => Get.to(() => const ScanPayScreen()),
            icon: const Icon(Icons.qr_code_scanner_rounded),
          ),
        ],
      ),
      body: AnimatedSwitcher(duration: 400.ms, child: _created ? _qrView() : _form()),
    );
  }

  Widget _form() => ListView(
    key: const ValueKey('form'),
    padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
    children: [
      TextField(
        controller: _total,
        onChanged: (_) => setState(() {}),
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800),
        decoration: const InputDecoration(labelText: 'Total bill (you paid)', prefixText: '₹ '),
      ),
      const SizedBox(height: 12),
      TextField(
        controller: _note,
        decoration: const InputDecoration(labelText: 'What for? (e.g. Dinner at Barbeque)'),
      ),
      const SizedBox(height: 12),
      Row(
        children: [
          Expanded(
            child: TextField(
              controller: _friend,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(labelText: 'Add friend'),
              onSubmitted: (_) => _addFriend(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton.filled(onPressed: _addFriend, icon: const Icon(Icons.person_add_rounded)),
        ],
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          const Chip(label: Text('You')),
          for (final f in _friends)
            Chip(label: Text(f), onDeleted: () => setState(() => _friends.remove(f))),
        ],
      ),
      const SizedBox(height: 20),
      if (share > 0)
        GlassCard(
          child: Column(
            children: [
              const Text('Each person pays', style: TextStyle(color: AppColors.muted)),
              AnimatedMoney(
                share,
                style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
              ),
              Text('${_friends.length + 1} people', style: const TextStyle(color: AppColors.muted)),
            ],
          ),
        ),
      const SizedBox(height: 20),
      GradientButton(
        label: 'Create split & show QR',
        icon: Icons.qr_code_2_rounded,
        onTap: share > 0 ? _create : null,
      ),
      const SizedBox(height: 12),
      const Text(
        'Friends with KaasuWise scan the QR to add it to their app. Works phone-to-phone, no internet.',
        textAlign: TextAlign.center,
        style: TextStyle(color: AppColors.muted, fontSize: 10),
      ),
    ],
  );

  void _addFriend() {
    final n = _friend.text.trim();
    if (n.isEmpty) return;
    setState(() {
      _friends.add(n);
      _friend.clear();
    });
  }

  Widget _qrView() {
    final payload = SplitPayload(c.userName.value, _note.text, share).encode();
    return ListView(
      key: const ValueKey('qr'),
      padding: const EdgeInsets.all(24),
      children: [
        const Text(
          'Ask friends to scan',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 20),
        Center(
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(24)),
            child: QrImageView(data: payload, size: 240),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Each owes you ${money(share)}',
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        const Text(
          'Added to your Udhaar list so you can track who paid back.',
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 24),
        GradientButton(label: 'Done', onTap: Get.back),
      ],
    );
  }
}
