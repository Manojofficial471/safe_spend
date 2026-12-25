import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../controllers/app_controller.dart';
import '../core/format.dart';
import '../core/theme.dart';
import '../core/upi.dart';
import '../core/widgets.dart';
import '../data/models.dart';
import 'tools/split_screen.dart';

class ScanPayScreen extends StatefulWidget {
  const ScanPayScreen({super.key});

  @override
  State<ScanPayScreen> createState() => _ScanPayScreenState();
}

class _ScanPayScreenState extends State<ScanPayScreen> {
  final _scanner = MobileScannerController(formats: const [BarcodeFormat.qrCode]);
  bool _handling = false;

  @override
  void dispose() {
    _scanner.dispose();
    super.dispose();
  }

  Future<void> _onDetect(BarcodeCapture cap) async {
    if (_handling) return;
    final raw = cap.barcodes.firstOrNull?.rawValue;
    if (raw == null) return;

    // Split-bill QR from another KaasuWise user.
    final split = SplitPayload.tryParse(raw);
    if (split != null) {
      _handling = true;
      HapticFeedback.heavyImpact();
      await _scanner.stop();
      await importSplit(split);
      if (mounted) Get.back();
      return;
    }

    final upi = UpiData.tryParse(raw);
    if (upi == null) return;
    _handling = true;
    HapticFeedback.heavyImpact();
    await _scanner.stop();
    if (!mounted) return;
    final done = await showAppSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => UpiPaySheet(upi: upi),
    );
    if (!mounted) return;
    if (done == true) {
      Get.back(); // payment logged → close scanner
      return;
    }
    _handling = false;
    await _scanner.start();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          MobileScanner(controller: _scanner, onDetect: _onDetect),
          const _ScanOverlay(),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  IconButton.filledTonal(
                    onPressed: Get.back,
                    icon: const Icon(Icons.close_rounded),
                  ),
                  const Spacer(),
                  IconButton.filledTonal(
                    onPressed: _scanner.toggleTorch,
                    icon: const Icon(Icons.flashlight_on_rounded),
                  ),
                ],
              ),
            ),
          ),
          Positioned(
            left: 24,
            right: 24,
            bottom: 60,
            child: Column(
              children: [
                const Text(
                  'Scan any UPI QR',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                const Text(
                  'We pre-fill the shop, you pay in your UPI app,\nand the expense is logged automatically.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white70),
                ),
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: () => Get.back(),
                  icon: const Icon(Icons.keyboard_rounded),
                  label: const Text('Enter manually instead'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ScanOverlay extends StatelessWidget {
  const _ScanOverlay();

  @override
  Widget build(BuildContext context) {
    const box = 260.0;
    return IgnorePointer(
      child: Stack(
        children: [
          ColorFiltered(
            colorFilter: const ColorFilter.mode(Colors.black54, BlendMode.srcOut),
            child: Stack(
              children: [
                Container(
                  decoration: const BoxDecoration(
                    color: Colors.black,
                    backgroundBlendMode: BlendMode.dstOut,
                  ),
                ),
                Center(
                  child: Container(
                    width: box,
                    height: box,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(32),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Center(
            child: Container(
              width: box,
              height: box,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(32),
                border: Border.all(color: AppColors.secondary, width: 3),
              ),
            ),
          ),
          Center(
            child: SizedBox(
              width: box - 30,
              height: box - 30,
              child: Align(
                alignment: Alignment.topCenter,
                child:
                    Container(
                          height: 3,
                          decoration: BoxDecoration(
                            gradient: AppColors.primaryGradient,
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.secondary.withValues(alpha: 0.8),
                                blurRadius: 12,
                              ),
                            ],
                          ),
                        )
                        .animate(onPlay: (c) => c.repeat(reverse: true))
                        .moveY(begin: 0, end: box - 33, duration: 1800.ms, curve: Curves.easeInOut),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Amount + category for a scanned UPI QR, then hand off to a UPI app.
class UpiPaySheet extends StatefulWidget {
  final UpiData upi;
  const UpiPaySheet({super.key, required this.upi});

  @override
  State<UpiPaySheet> createState() => _UpiPaySheetState();
}

class _UpiPaySheetState extends State<UpiPaySheet> with WidgetsBindingObserver {
  final c = Get.find<AppController>();
  late final _amount = TextEditingController(text: _startAmount(widget.upi.amount));
  late final Merchant? _known = c.merchants[widget.upi.vpa];
  late String _cat = _known?.categoryId ?? 'grocery';
  late bool _want = categoryById(_cat).defaultWant;
  bool _waitingForPayment = false;

  double get amount => double.tryParse(_amount.text) ?? 0;

  static String _startAmount(double? a) =>
      a == null ? '' : a.toStringAsFixed(a == a.roundToDouble() ? 0 : 2);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// When the user comes back from the UPI app, ask if payment went through.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _waitingForPayment) {
      _waitingForPayment = false;
      _confirm();
    }
  }

  Future<void> _pay({String? iosScheme}) async {
    if (amount <= 0) return;
    HapticFeedback.mediumImpact();
    final ok = await launchUpi(widget.upi, amount, iosScheme: iosScheme);
    if (!ok) {
      Get.snackbar(
        'No UPI app found',
        'Install GPay / PhonePe / Paytm, or log it manually.',
        snackPosition: SnackPosition.TOP,
        colorText: AppColors.text,
      );
      return;
    }
    _waitingForPayment = true;
    // If the app is left before logging, remind in 10 minutes.
    c.setPendingScan(widget.upi.name, amount);
  }

  void _payTapped() {
    if (!Platform.isIOS) {
      _pay();
      return;
    }
    showAppSheet(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Pay with', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            ),
            for (final app in iosUpiApps)
              ListTile(
                title: Text(app.label),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () {
                  Navigator.pop(context);
                  _pay(iosScheme: app.scheme);
                },
              ),
          ],
        ),
      ),
    );
  }

  /// For when the UPI app warns about or blocks a payment opened from another
  /// app: copy the UPI ID and let the user pay from inside their own app.
  Future<void> _payByUpiId() async {
    if (amount <= 0) return;
    await Clipboard.setData(ClipboardData(text: widget.upi.vpa));
    final apps = await installedUpiApps();
    if (!mounted) return;
    showAppSheet(
      context: context,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.fromLTRB(20, 20, 20, 6),
                child: Text(
                  'UPI ID copied',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
                child: Text(
                  'Open your UPI app, choose "Pay to UPI ID", paste '
                  '${widget.upi.vpa} and pay ${moneyExact(amount)}. '
                  'Check the name before you pay, then come back here to log it.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
              for (final app in apps)
                ListTile(
                  title: Text('Open ${app.label}'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () async {
                    Navigator.pop(sheet);
                    _waitingForPayment = await openUpiApp(app);
                    if (_waitingForPayment) c.setPendingScan(widget.upi.name, amount);
                  },
                ),
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _confirm() async {
    var blocked = false;
    final paid = await Get.dialog<bool>(
      AlertDialog(
        title: const Text('Did the payment go through?'),
        content: Text('${moneyExact(amount)} to ${widget.upi.name}'),
        actions: [
          TextButton(
            onPressed: () {
              blocked = true;
              Get.back(result: false);
            },
            child: const Text('It was blocked'),
          ),
          TextButton(onPressed: () => Get.back(result: false), child: const Text('No')),
          FilledButton(onPressed: () => Get.back(result: true), child: const Text('Yes, log it')),
        ],
      ),
    );
    if (paid == true) {
      await _log();
    } else {
      await c.clearPendingScan();
      if (blocked && mounted) await _payByUpiId();
    }
  }

  Future<void> _log() async {
    await c.addExpense(
      amount: amount,
      categoryId: _cat,
      merchant: widget.upi.name,
      upiId: widget.upi.vpa,
      isWant: _want,
      payMode: 'upi',
    );
    if (!mounted) return;
    Navigator.pop(context, true);
    Get.snackbar(
      'Paid & logged',
      '${money(c.leftToday)} still safe to spend today',
      snackPosition: SnackPosition.TOP,
      colorText: AppColors.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final hrs = c.workHours(amount);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.primary.withValues(alpha: 0.2),
                  child: Text(
                    widget.upi.name.characters.first.toUpperCase(),
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.upi.name,
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                      ),
                      Text(widget.upi.vpa, style: const TextStyle(color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
            if (_known != null)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Pill(
                    'Remembered: ${categoryById(_known.categoryId).name} · last paid ${money(_known.lastAmount)}',
                    icon: Icons.history_rounded,
                    color: AppColors.good,
                  ),
                ),
              ),
            const SizedBox(height: 16),
            TextField(
              controller: _amount,
              autofocus: widget.upi.amount == null,
              readOnly: widget.upi.amountLocked,
              onChanged: (_) => setState(() {}),
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d*\.?\d{0,2}'))],
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 42, fontWeight: FontWeight.w900),
              decoration: const InputDecoration(
                prefixText: '₹ ',
                hintText: '0',
                filled: false,
                border: InputBorder.none,
              ),
            ),
            if (amount > 0)
              Center(
                child: Wrap(
                  spacing: 8,
                  children: [
                    if (hrs > 0) Pill(hoursLabel(hrs), icon: Icons.schedule_rounded),
                    if (amount > c.leftToday)
                      const Pill(
                        'Above today\'s limit',
                        color: AppColors.warn,
                        icon: Icons.error_outline_rounded,
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 14),
            SizedBox(
              height: 44,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final cat in categories)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        avatar: Icon(cat.icon, size: 16),
                        label: Text(cat.name),
                        selected: _cat == cat.id,
                        onSelected: (_) => setState(() {
                          _cat = cat.id;
                          _want = cat.defaultWant;
                        }),
                      ),
                    ),
                ],
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('This is a "want" (not a need)'),
              value: _want,
              onChanged: (v) => setState(() => _want = v),
            ),
            const SizedBox(height: 8),
            GradientButton(
              label: amount > 0 ? 'Pay ${moneyExact(amount)} via UPI' : 'Enter amount',
              icon: Icons.bolt_rounded,
              onTap: amount > 0 ? _payTapped : null,
            ),
            if (widget.upi.amountTypedInUpiApp && amount > 0)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Text(
                  'This shop\'s QR is protected, so type ${moneyExact(amount)} again in your UPI app.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: AppColors.muted),
                ),
              ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: amount > 0 ? _payByUpiId : null,
              child: const Text('Risk warning? Copy UPI ID instead'),
            ),
            TextButton(
              onPressed: amount > 0 ? _log : null,
              child: const Text('Already paid? Just log it'),
            ),
          ],
        ),
      ),
    );
  }
}
