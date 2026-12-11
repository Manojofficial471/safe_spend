import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../controllers/app_controller.dart';
import 'card_view.dart';
import 'coin_jar.dart';
import 'format.dart';
import 'theme.dart';

/// Entry animations the user can pick in Settings. Key → (name, description, icon).
const moneyAnimations = <String, (String, String, IconData)>{
  'jar': ('Coin jar', 'Coins drop into a glass jar', Icons.savings_outlined),
  'printer': ('Receipt printer', 'Prints a slip with the amount', Icons.receipt_long_outlined),
  'rain': ('Coin rain', 'Coins rain down into a heap', Icons.grain_rounded),
  'wallet': ('Wallet', '₹ notes slide into a wallet', Icons.account_balance_wallet_outlined),
  'flip': ('Coin flip', 'A coin flips into a coin bank', Icons.toll_outlined),
  'card': ('Card tap', 'A card taps a payment terminal', Icons.credit_card_rounded),
  'off': ('Off', 'Just a short message, no animation', Icons.block_rounded),
};

/// Plays after an expense / income / jar deposit is saved, in the style
/// chosen in Settings (or [style] to preview one).
Future<void> showMoneyAnimation({
  required bool income,
  required double amount,
  required double before,
  required double after,
  required double capacity,
  String? caption,
  String? title,
  String balanceLabel = 'AVAILABLE COINS',
  String? style,
  CardFace? card,
}) {
  // Card spends always use the card animation.
  final s = card != null ? 'card' : (style ?? Get.find<AppController>().animStyle.value);
  final heading = title ?? (income ? 'INCOME ADDED' : 'SPENT');
  if (s == 'off' || !moneyAnimations.containsKey(s)) {
    Get.snackbar(
      '${income ? '+' : '−'} ${money(amount)}',
      caption ?? '$balanceLabel ${money(after)}'.toLowerCase().capitalizeFirst!,
      snackPosition: SnackPosition.TOP,
      backgroundColor: AppColors.surface2,
      colorText: AppColors.text,
      margin: const EdgeInsets.all(12),
      borderRadius: 16,
      duration: const Duration(seconds: 2),
    );
    return Future.value();
  }
  final nav = Get.key.currentState;
  if (nav == null) return Future.value();
  return nav.push(
    PageRouteBuilder(
      opaque: false,
      barrierDismissible: true,
      barrierColor: Colors.black.withValues(alpha: 0.92),
      transitionDuration: const Duration(milliseconds: 220),
      reverseTransitionDuration: const Duration(milliseconds: 220),
      pageBuilder: (_, _, _) => _MoneyBurst(
        style: s,
        income: income,
        amount: amount,
        before: before,
        after: after,
        capacity: capacity,
        caption: caption,
        title: heading,
        balanceLabel: balanceLabel,
        card: card,
      ),
      transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
    ),
  );
}

/// What the card animation draws on the card face.
typedef CardFace = ({String bank, String last4, String network, String holder});

/// 0 → 1: how far a balance has moved from before to after at animation
/// position [v] (shared by the scene and the counter under it).
double moneyProgress(bool income, double v) => income
    ? Curves.easeOut.transform(((v - 0.15) / 0.7).clamp(0.0, 1.0))
    : Curves.easeOut.transform(((v - 0.08) / 0.6).clamp(0.0, 1.0));

class _MoneyBurst extends StatefulWidget {
  final String style, title, balanceLabel;
  final bool income;
  final double amount, before, after, capacity;
  final String? caption;
  final CardFace? card;
  const _MoneyBurst({
    required this.style,
    required this.title,
    required this.balanceLabel,
    required this.income,
    required this.amount,
    required this.before,
    required this.after,
    required this.capacity,
    this.caption,
    this.card,
  });

  @override
  State<_MoneyBurst> createState() => _MoneyBurstState();
}

class _MoneyBurstState extends State<_MoneyBurst> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2300),
  );
  bool _closed = false;

  @override
  void initState() {
    super.initState();
    _c.forward().whenComplete(() async {
      await Future.delayed(const Duration(milliseconds: 900));
      _close();
    });
  }

  void _close() {
    if (_closed || !mounted) return;
    _closed = true;
    Navigator.of(context).maybePop();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  static const _label = TextStyle(
    fontSize: 9,
    letterSpacing: 2,
    fontWeight: FontWeight.w700,
    color: AppColors.muted,
  );

  @override
  Widget build(BuildContext context) {
    final sign = widget.income ? '+' : '−';
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _close,
      child: Material(
        color: Colors.transparent,
        child: SafeArea(
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.white24),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(widget.title, style: _label),
                ).animate().fadeIn(duration: 300.ms).slideY(begin: -0.4),
                const SizedBox(height: 10),
                Text(
                      '$sign ${money(widget.amount)}',
                      style: const TextStyle(
                        fontSize: 38,
                        fontWeight: FontWeight.w900,
                        letterSpacing: -1,
                      ),
                    )
                    .animate()
                    .fadeIn(delay: 80.ms, duration: 350.ms)
                    .scaleXY(begin: 0.85, curve: Curves.easeOutBack),
                SizedBox.fromSize(
                  size: MoneyScene.stage,
                  // Clip only the top so nothing slides over the amount above.
                  child: ClipRect(
                    clipper: const _BelowClip(),
                    child: MoneyScene(
                      animation: _c,
                      style: widget.style,
                      income: widget.income,
                      amount: widget.amount,
                      before: widget.before,
                      after: widget.after,
                      capacity: widget.capacity,
                      caption: widget.caption,
                      balanceLabel: widget.balanceLabel,
                      card: widget.card,
                      haptics: true,
                    ),
                  ),
                ),
                Text(widget.balanceLabel, style: _label),
                const SizedBox(height: 4),
                AnimatedBuilder(
                  animation: _c,
                  builder: (_, _) => Text(
                    money(
                      widget.before +
                          (widget.after - widget.before) * moneyProgress(widget.income, _c.value),
                    ),
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800),
                  ),
                ),
                if (widget.caption != null) ...[
                  const SizedBox(height: 10),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 40),
                    child: Text(
                      widget.caption!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.muted, fontSize: 11),
                    ),
                  ).animate().fadeIn(delay: 900.ms),
                ],
                const SizedBox(height: 28),
                const Text(
                  'Tap anywhere to continue',
                  style: TextStyle(color: Colors.white30, fontSize: 10),
                ).animate().fadeIn(delay: 1400.ms),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One animation scene (280×380) driven by [animation] 0 → 1. Used by the
/// full-screen entry animation and by onboarding (looping).
class MoneyScene extends StatefulWidget {
  static const stage = Size(280, 380);

  final Animation<double> animation;
  final String style;
  final bool income;
  final double amount, before, after, capacity;
  final String? caption;
  final String balanceLabel;
  final CardFace? card;
  final bool haptics;
  const MoneyScene({
    super.key,
    required this.animation,
    required this.style,
    required this.income,
    required this.amount,
    required this.before,
    required this.after,
    required this.capacity,
    this.caption,
    this.balanceLabel = 'AVAILABLE COINS',
    this.card,
    this.haptics = false,
  });

  @override
  State<MoneyScene> createState() => _MoneySceneState();
}

class _MoneySceneState extends State<MoneyScene> {
  final _rnd = math.Random();
  late final List<double> _j = List.generate(32, (_) => _rnd.nextDouble() * 2 - 1);
  late final List<double> _k = List.generate(32, (_) => _rnd.nextDouble());

  double get _v => widget.animation.value;

  int get _n => widget.amount < 100
      ? 4
      : widget.amount < 1000
      ? 6
      : widget.amount < 10000
      ? 8
      : 10;
  int get _notes => widget.amount < 1000 ? 2 : (widget.amount < 10000 ? 3 : 4);

  List<double> get _hits => switch (widget.style) {
    'rain' => List.generate(8, (i) => 0.25 + i * 0.06),
    'printer' => List.generate(9, (i) => 0.12 + i * 0.065),
    'flip' => [0.62],
    'card' => [0.36, 0.6],
    'wallet' => List.generate(_notes, (i) => _noteStart(i) + 0.3),
    _ => List.generate(_n, (i) => _start(i) + (widget.income ? _len : 0.02)),
  };
  int _hit = 0;
  double _lastV = 0;

  double get _cap => math.max(1, math.max(widget.capacity, math.max(widget.before, widget.after)));
  double _lvl(double v) => v <= 0 ? 0 : (v / _cap).clamp(0.05, 1.0);
  double get _progress => moneyProgress(widget.income, _v);
  double get _level => _lvl(widget.before) + (_lvl(widget.after) - _lvl(widget.before)) * _progress;

  double _start(int i) => (widget.income ? 0.06 : 0.1) + i * (0.55 / _n);
  static const _len = 0.28;
  double _noteStart(int i) => 0.08 + i * (0.5 / _notes);

  @override
  void initState() {
    super.initState();
    widget.animation.addListener(_tick);
  }

  @override
  void dispose() {
    widget.animation.removeListener(_tick);
    super.dispose();
  }

  void _tick() {
    if (_v < _lastV) _hit = 0; // looped
    _lastV = _v;
    if (!widget.haptics) return;
    final hits = _hits;
    while (_hit < hits.length && _v >= hits[_hit]) {
      _hit++;
      widget.style == 'flip' || widget.style == 'card'
          ? HapticFeedback.mediumImpact()
          : HapticFeedback.lightImpact();
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: widget.animation,
    builder: (_, _) => switch (widget.style) {
      'printer' => _printerScene(),
      'rain' => _rainScene(),
      'wallet' => _walletScene(),
      'flip' => _flipScene(),
      'card' => _cardScene(),
      _ => _jarScene(),
    },
  );

  /// A spinning ₹ coin centred on [x],[y].
  Widget _coin(
    double x,
    double y,
    double t, {
    double size = 34,
    double opacity = 1,
    double scale = 1,
    double angle = 0,
  }) => Positioned(
    left: x - size / 2,
    top: y - size / 2,
    child: Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: scale,
        child: Transform.rotate(
          angle: angle,
          child: CoinSpin(
            t: t,
            child: RupeeCoin(size: size),
          ),
        ),
      ),
    ),
  );

  double _local(int i) => ((_v - _start(i)) / _len).clamp(0.0, 1.0);

  // ─────────── 1. Coin jar ───────────

  Widget _jarScene() {
    const jar = Size(180, 240);
    const origin = Offset(50, 130);
    final level = _level;
    final cx = origin.dx + jar.width / 2;
    final slotY = origin.dy;
    final pileY = origin.dy + CoinJarPainter.pileTop(jar, level);
    final coins = <Widget>[];
    for (var i = 0; i < _n; i++) {
      final t = _local(i);
      if (t <= 0 || t >= 1) continue;
      final j = _j[i];
      if (widget.income) {
        final startY = slotY - 120 - 20 * j.abs();
        final endY = pileY - 20;
        final e = Curves.easeIn.transform(t);
        coins.add(
          _coin(
            cx + j * 46 * (1 - Curves.easeIn.transform(math.min(1, t * 1.8))),
            startY + (endY - startY) * e,
            t,
            opacity: t > 0.85 ? (1 - t) / 0.15 : 1,
            angle: j * t * math.pi,
          ),
        );
      } else {
        final startY = pileY - 14;
        final peakY = slotY - 90 - 40 * j.abs();
        coins.add(
          _coin(
            cx + j * 120 * Curves.easeIn.transform(t),
            startY + (peakY - startY) * Curves.easeOut.transform(t) + 160 * t * t * t,
            t,
            opacity: t < 0.75 ? 1 : (1 - t) / 0.25,
            scale: 1 - 0.25 * t,
            angle: j * t * math.pi,
          ),
        );
      }
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _floorShadow(origin.dx + 10, origin.dy + jar.height - 6, jar.width - 20),
        Positioned(
          left: origin.dx,
          top: origin.dy,
          child: CustomPaint(size: jar, painter: CoinJarPainter(level, seed: 11)),
        ),
        ...coins,
      ],
    );
  }

  // ─────────── 2. Receipt printer ───────────

  static const _printer = Rect.fromLTWH(30, 14, 220, 86);
  static const _slipY = 92.0; // where paper leaves the printer
  static const _slipH = 262.0;

  Widget _printerScene() {
    final v = _v;
    final printed = Curves.easeInOut.transform(((v - 0.08) / 0.62).clamp(0.0, 1.0));
    final printing = v > 0.08 && v < 0.7;
    final shake = printing ? math.sin(v * 240) * 0.9 : 0.0;
    // Once printed, the slip is "torn off": drops a little and tilts.
    final tear = Curves.easeOutBack.transform(((v - 0.74) / 0.22).clamp(0.0, 1.0));
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _floorShadow(60, 352, 160),
        // Paper is only visible below the printer's slot.
        Positioned(
          left: 0,
          right: 0,
          top: _slipY,
          height: 380 - _slipY + 40,
          child: ClipRect(
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 50,
                  top: _slipH * printed - _slipH + 10 * tear,
                  child: Transform.rotate(
                    angle: -0.035 * tear,
                    alignment: Alignment.topCenter,
                    child: _Receipt(
                      income: widget.income,
                      amount: widget.amount,
                      after: widget.after,
                      caption: widget.caption,
                      balanceLabel: widget.balanceLabel,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Positioned(
          left: _printer.left + shake,
          top: _printer.top,
          child: CustomPaint(
            size: _printer.size,
            painter: _PrinterPainter(led: printing ? math.sin(v * 70) > 0 : v >= 0.7),
          ),
        ),
      ],
    );
  }

  // ─────────── 3. Coin rain ───────────

  static const _heapMax = 30.0;

  Widget _rainScene() {
    final v = _v;
    final heap = _level * _heapMax;
    final top = _HeapPainter.topY(heap);
    final coins = <Widget>[];
    const m = 16;
    for (var i = 0; i < m; i++) {
      final j = _j[i], k = _k[i];
      final size = 24 + 14 * k;
      if (widget.income) {
        // Rain falls across the stage and funnels onto the heap.
        final t = ((v - (0.04 + i * 0.03)) / 0.42).clamp(0.0, 1.0);
        if (t <= 0 || t >= 1) continue;
        final e = Curves.easeIn.transform(t);
        final x0 = 140 + j * 130, x1 = 140 + j * 50;
        coins.add(
          _coin(
            x0 + (x1 - x0) * e,
            -30 + (top - 6 + 30) * e,
            t * 1.4,
            size: size,
            opacity: t > 0.9 ? (1 - t) / 0.1 : 1,
            angle: j * 0.6 * (1 - t),
          ),
        );
      } else {
        // Coins spring off the heap in a fountain.
        final t = ((v - (0.05 + i * 0.018)) / 0.6).clamp(0.0, 1.0);
        if (t <= 0 || t >= 1) continue;
        final a = -math.pi / 2 + j * 0.9;
        final speed = 330 + 110 * k;
        coins.add(
          _coin(
            140 + j * 30 + math.cos(a) * speed * t,
            top + math.sin(a) * speed * t + 520 * t * t,
            t * 1.6,
            size: size,
            opacity: t < 0.65 ? 1 : (1 - t) / 0.35,
            angle: j * t * math.pi * 2,
          ),
        );
      }
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _floorShadow(40, 352, 200),
        Positioned.fill(child: CustomPaint(painter: _HeapPainter(heap, v))),
        ...coins,
      ],
    );
  }

  // ─────────── 4. Wallet with ₹ notes ───────────

  static const _wallet = Rect.fromLTWH(50, 170, 180, 130);
  static const _pocketTop = 222.0;

  Widget _walletScene() {
    final peekBefore = (_lvl(widget.before) * 3).ceil().clamp(1, 3);
    final notes = <Widget>[];

    Widget note(double x, double y, double angle, double opacity) => Positioned(
      left: x - 75,
      top: y,
      child: Opacity(
        opacity: opacity.clamp(0.0, 1.0),
        child: Transform.rotate(angle: angle, child: const _RupeeNote()),
      ),
    );

    // Notes already in the wallet, peeking out above the pocket.
    for (var i = 0; i < peekBefore; i++) {
      final leaving = !widget.income && i >= peekBefore - math.min(peekBefore, _notes);
      if (leaving && _v > _noteStart(peekBefore - 1 - i)) continue;
      notes.add(note(140 + (i - 1) * 8, _pocketTop - 44 + i * 6, (i - 1) * 0.04, 1));
    }

    for (var i = 0; i < _notes; i++) {
      final t = ((_v - _noteStart(i)) / 0.34).clamp(0.0, 1.0);
      if (t <= 0) continue;
      final j = _j[i];
      if (widget.income) {
        final e = Curves.easeInCubic.transform(t);
        final endY = _pocketTop - 50 + i * 5;
        notes.add(note(140 + j * 40 * (1 - e), -90 + (endY + 90) * e, j * 0.5 * (1 - e), 1));
      } else {
        if (t >= 1) continue;
        final e = Curves.easeOut.transform(t);
        notes.add(
          note(
            140 + j * 110 * e,
            _pocketTop - 44 - 260 * e,
            j * 0.8 * e,
            t < 0.6 ? 1 : (1 - t) / 0.4,
          ),
        );
      }
    }

    // Wallet squashes a little each time a note lands.
    var bump = 0.0;
    for (final h in _hits) {
      final d = (_v - h).abs();
      if (d < 0.06) bump = math.max(bump, 1 - d / 0.06);
    }
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _floorShadow(_wallet.left + 10, _wallet.bottom - 4, _wallet.width - 20),
        Positioned.fill(
          child: CustomPaint(painter: _WalletPainter(back: true, bump: bump)),
        ),
        ...notes,
        Positioned.fill(
          child: CustomPaint(painter: _WalletPainter(back: false, bump: bump)),
        ),
      ],
    );
  }

  // ─────────── 5. Coin flip into a coin bank ───────────

  static const _slotY = 236.0;

  Widget _flipScene() {
    final v = _v;
    double y, spin, opacity = 1, scale = 1;
    if (widget.income) {
      final t = ((v - 0.05) / 0.6).clamp(0.0, 1.0);
      // Toss up, hang for a moment, then drop through the slot.
      y = t < 0.4
          ? 140 - 90 * Curves.easeOut.transform(t / 0.4)
          : 50 + (_slotY + 60 - 50) * Curves.easeIn.transform((t - 0.4) / 0.6);
      spin = t * 3;
    } else {
      final t = ((v - 0.08) / 0.65).clamp(0.0, 1.0);
      y = _slotY + 50 - 240 * Curves.easeOutCubic.transform(t);
      spin = t * 3;
      opacity = t < 0.72 ? 1 : (1 - t) / 0.28;
      scale = 1 - 0.3 * t;
    }
    final hit = widget.income ? 0.62 : 0.14;
    final burst = ((v - hit) / 0.32).clamp(0.0, 1.0);
    final d = (v - hit).abs();
    final bump = d < 0.07 ? 1 - d / 0.07 : 0.0;
    final near = (1 - ((_slotY - y) / 200).clamp(0.0, 1.0)) * (y < _slotY + 10 ? 1 : 0);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _floorShadow(50, _slotY + 112, 180),
        Positioned.fill(
          child: CustomPaint(painter: _BankPainter(_slotY, burst, near * opacity, bump)),
        ),
        // Only the part of the coin above the slot is visible.
        Positioned.fill(
          child: ClipRect(
            clipper: const _AboveClip(_slotY + 2),
            child: Stack(
              clipBehavior: Clip.none,
              children: [_coin(140, y, spin, size: 92, opacity: opacity, scale: scale)],
            ),
          ),
        ),
      ],
    );
  }

  Widget _floorShadow(double left, double top, double width) => Positioned(
    left: left,
    top: top,
    child: Container(
      width: width,
      height: 14,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: RadialGradient(
          colors: [Colors.white.withValues(alpha: 0.12), Colors.transparent],
        ),
      ),
    ),
  );

  // ─────────── 6. Card tap on a payment terminal ───────────

  Widget _cardScene() {
    final v = _v;
    final card = widget.card ?? (bank: 'KaasuWise', last4: '0000', network: 'visa', holder: '');
    // Card glides in, taps the terminal, then lifts away.
    final enter = Curves.easeOutCubic.transform((v / 0.3).clamp(0.0, 1.0));
    final tap = Curves.easeInOut.transform(((v - 0.3) / 0.12).clamp(0.0, 1.0));
    final lift = Curves.easeInOutCubic.transform(((v - 0.62) / 0.25).clamp(0.0, 1.0));
    final x = 300 - 260 * enter;
    final y = 20 + 70 * enter + 34 * tap - 70 * lift;
    final angle = -0.35 + 0.27 * enter + 0.08 * lift;
    final waves = ((v - 0.34) / 0.3).clamp(0.0, 1.0);
    final phase = v < 0.36 ? 0 : (v < 0.6 ? 1 : 2);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        _floorShadow(70, 352, 140),
        Positioned.fill(
          child: CustomPaint(
            painter: _TerminalPainter(waves: waves, ok: phase == 2),
          ),
        ),
        // Terminal screen text
        Positioned(
          left: 86,
          top: 212,
          width: 108,
          height: 56,
          child: Center(
            child: AnimatedSwitcher(
              duration: const Duration(milliseconds: 180),
              child: switch (phase) {
                0 => Text(
                  money(widget.amount),
                  key: const ValueKey(0),
                  style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900),
                ),
                1 => Text(
                  'PROCESSING${'.' * (1 + (v * 20).floor() % 3)}',
                  key: const ValueKey(1),
                  style: const TextStyle(fontSize: 8, letterSpacing: 1, color: Colors.white70),
                ),
                _ => Row(
                  key: const ValueKey(2),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.check_circle_rounded, size: 14),
                    const SizedBox(width: 4),
                    Text(
                      widget.income ? 'RECEIVED' : 'APPROVED',
                      style: const TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1,
                      ),
                    ),
                  ],
                ),
              },
            ),
          ),
        ),
        Positioned(
          left: x,
          top: y,
          child: Opacity(
            opacity: (enter * 1.5).clamp(0.0, 1.0),
            child: Transform.rotate(
              angle: angle,
              child: CreditCardView(
                bank: card.bank,
                last4: card.last4,
                network: card.network,
                holder: card.holder,
                width: 200,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

// ─────────────────────────── Painters ───────────────────────────

/// A triangular heap of side-view coins holding [count] coins, with a
/// glint that travels over it.
class _HeapPainter extends CustomPainter {
  final double count, t;
  _HeapPainter(this.count, this.t);

  static const _rows = [8, 7, 6, 5, 4];
  static const _base = 342.0, _step = 11.0, _gap = 25.0;

  /// Y of the top of a heap holding [count] coins.
  static double topY(double count) {
    var left = count, row = 0;
    while (row < _rows.length && left > _rows[row]) {
      left -= _rows[row];
      row++;
    }
    return _base - row * _step - 8;
  }

  @override
  void paint(Canvas canvas, Size size) {
    var i = 0;
    for (var r = 0; r < _rows.length; r++) {
      final n = _rows[r];
      for (var k = 0; k < n; k++, i++) {
        final alpha = (count - i).clamp(0.0, 1.0);
        if (alpha <= 0) return;
        final x = size.width / 2 + (k - (n - 1) / 2) * _gap + math.sin(i * 7.3) * 3;
        final y = _base - r * _step + math.cos(i * 3.1) * 1.5;
        CoinJarPainter.paintSideCoin(
          canvas,
          Offset(x, y),
          40,
          14,
          alpha,
          (math.sin(i * 5.7) + 1) / 2,
        );
      }
    }
    // Moving glint across the heap.
    final gx = size.width * (t * 1.6 - 0.3);
    canvas.drawCircle(
      Offset(gx, topY(count) + 12),
      18,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.18)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 14),
    );
  }

  @override
  bool shouldRepaint(_HeapPainter old) => old.count != count || old.t != t;
}

/// Small receipt printer with a paper exit slot along its bottom.
class _PrinterPainter extends CustomPainter {
  final bool led;
  _PrinterPainter({required this.led});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: 0.8);
    // Paper roll cover
    final roll = RRect.fromRectAndRadius(
      Rect.fromLTWH(size.width * 0.18, 0, size.width * 0.64, 22),
      const Radius.circular(11),
    );
    canvas.drawRRect(roll, Paint()..color = const Color(0xFF242424));
    canvas.drawRRect(roll, stroke);
    // Body
    final body = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 12, size.width, size.height - 12),
      const Radius.circular(18),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFF171717));
    canvas.drawRRect(body, stroke);
    // Name plate
    final tp = TextPainter(
      text: const TextSpan(
        text: 'KAASUWISE',
        style: TextStyle(
          color: Color(0xFF8C8C8C),
          fontSize: 9,
          letterSpacing: 3,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, const Offset(20, 32));
    // Buttons + status light
    for (var i = 0; i < 2; i++) {
      canvas.drawCircle(Offset(size.width - 58 + i * 18, 38), 5, stroke..strokeWidth = 1.5);
    }
    canvas.drawCircle(
      Offset(size.width - 22, 38),
      4,
      Paint()..color = led ? Colors.white : const Color(0xFF3A3A3A),
    );
    if (led) {
      canvas.drawCircle(
        Offset(size.width - 22, 38),
        9,
        Paint()
          ..color = Colors.white.withValues(alpha: 0.25)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
      );
    }
    // Paper exit slot
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(size.width / 2 - 98, size.height - 12, 196, 7),
        const Radius.circular(4),
      ),
      Paint()..color = Colors.black,
    );
  }

  @override
  bool shouldRepaint(_PrinterPainter old) => old.led != led;
}

/// The printed slip: amount, type, balance, barcode, torn edges.
class _Receipt extends StatelessWidget {
  final bool income;
  final double amount, after;
  final String? caption;
  final String balanceLabel;
  const _Receipt({
    required this.income,
    required this.amount,
    required this.after,
    required this.balanceLabel,
    this.caption,
  });

  static const _ink = Color(0xFF1A1A1A);
  static const _mono = TextStyle(
    color: _ink,
    fontFamily: 'Courier',
    fontFamilyFallback: ['monospace'],
    fontSize: 10,
    fontWeight: FontWeight.w700,
  );

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    Widget row(String l, String r) => Row(
      children: [
        Expanded(
          child: Text(l, style: _mono.copyWith(color: const Color(0xFF555555))),
        ),
        Text(r, style: _mono),
      ],
    );
    return ClipPath(
      clipper: const _ZigzagClip(),
      child: Container(
        width: 180,
        height: _MoneySceneState._slipH,
        color: const Color(0xFFF3F3F3),
        padding: const EdgeInsets.fromLTRB(14, 16, 14, 14),
        child: Column(
          children: [
            Text('KAASUWISE', style: _mono.copyWith(fontSize: 12, letterSpacing: 3)),
            const SizedBox(height: 2),
            Text(
              DateFormat('dd MMM yyyy  h:mm a').format(now).toUpperCase(),
              style: _mono.copyWith(fontSize: 8, color: const Color(0xFF666666)),
            ),
            const _Dashes(),
            row('TYPE', income ? 'INCOME' : 'EXPENSE'),
            const SizedBox(height: 8),
            FittedBox(
              child: Text(
                '${income ? '+' : '-'}${money(amount)}',
                style: _mono.copyWith(fontSize: 26, fontWeight: FontWeight.w900),
              ),
            ),
            if (caption != null) ...[
              const SizedBox(height: 4),
              Text(
                caption!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: _mono.copyWith(fontSize: 8, color: const Color(0xFF555555)),
              ),
            ],
            const _Dashes(),
            row(balanceLabel.split(' ').last, money(after)),
            const _Dashes(),
            const Spacer(),
            const _Barcode(),
            const SizedBox(height: 6),
            Text('THANK YOU', style: _mono.copyWith(fontSize: 8, letterSpacing: 3)),
          ],
        ),
      ),
    );
  }
}

class _Dashes extends StatelessWidget {
  const _Dashes();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: List.generate(
        19,
        (_) => Expanded(
          child: Container(
            height: 1,
            margin: const EdgeInsets.symmetric(horizontal: 1.5),
            color: const Color(0xFF9A9A9A),
          ),
        ),
      ),
    ),
  );
}

class _Barcode extends StatelessWidget {
  const _Barcode();

  @override
  Widget build(BuildContext context) {
    final r = math.Random(42);
    return SizedBox(
      height: 26,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: List.generate(
          34,
          (_) => Container(
            width: r.nextBool() ? 1.5 : 3,
            margin: EdgeInsets.only(right: r.nextBool() ? 1.5 : 2.5),
            color: const Color(0xFF1A1A1A),
          ),
        ),
      ),
    );
  }
}

/// Saw-tooth top and bottom edges, like torn receipt paper.
class _ZigzagClip extends CustomClipper<Path> {
  const _ZigzagClip();

  @override
  Path getClip(Size size) {
    const tooth = 6.0, depth = 4.0;
    final p = Path()..moveTo(0, depth);
    for (var x = 0.0; x < size.width; x += tooth) {
      p.lineTo(x + tooth / 2, 0);
      p.lineTo(x + tooth, depth);
    }
    p.lineTo(size.width, size.height - depth);
    for (var x = size.width; x > 0; x -= tooth) {
      p.lineTo(x - tooth / 2, size.height);
      p.lineTo(x - tooth, size.height - depth);
    }
    return p..close();
  }

  @override
  bool shouldReclip(_ZigzagClip old) => false;
}

/// Monochrome wallet; drawn in two passes so notes can sit inside it.
class _WalletPainter extends CustomPainter {
  final bool back;
  final double bump;
  _WalletPainter({required this.back, required this.bump});

  @override
  void paint(Canvas canvas, Size size) {
    const w = _MoneySceneState._wallet;
    final squash = 1 - 0.03 * bump;
    canvas.save();
    canvas.translate(w.center.dx, w.bottom);
    canvas.scale(1 + 0.02 * bump, squash);
    canvas.translate(-w.center.dx, -w.bottom);
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: 0.8);
    if (back) {
      final body = RRect.fromRectAndRadius(w, const Radius.circular(22));
      canvas.drawRRect(body, Paint()..color = const Color(0xFF151515));
      canvas.drawRRect(body, stroke);
    } else {
      const top = _MoneySceneState._pocketTop;
      final pocket = RRect.fromRectAndCorners(
        Rect.fromLTRB(w.left, top, w.right, w.bottom),
        bottomLeft: const Radius.circular(22),
        bottomRight: const Radius.circular(22),
        topLeft: const Radius.circular(8),
        topRight: const Radius.circular(8),
      );
      canvas.drawRRect(pocket, Paint()..color = const Color(0xFF202020));
      canvas.drawRRect(pocket, stroke);
      // Stitching
      final dash = Paint()
        ..color = Colors.white.withValues(alpha: 0.25)
        ..strokeWidth = 1.2;
      for (var x = w.left + 16; x < w.right - 16; x += 10) {
        canvas.drawLine(Offset(x, top + 8), Offset(x + 5, top + 8), dash);
      }
      // Clasp
      final clasp = RRect.fromRectAndRadius(
        Rect.fromLTWH(w.right - 46, top + 22, 46, 34),
        const Radius.circular(10),
      );
      canvas.drawRRect(clasp, Paint()..color = Colors.white);
      canvas.drawCircle(
        Offset(w.right - 26, top + 39),
        5,
        Paint()..color = const Color(0xFF202020),
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WalletPainter old) => old.bump != bump || old.back != back;
}

/// A silver ₹ banknote.
class _RupeeNote extends StatelessWidget {
  const _RupeeNote();

  @override
  Widget build(BuildContext context) => Container(
    width: 150,
    height: 72,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        colors: [Color(0xFFF2F2F2), Color(0xFFBDBDBD)],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ),
      borderRadius: BorderRadius.circular(8),
      boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 6, offset: Offset(0, 2))],
    ),
    padding: const EdgeInsets.all(5),
    child: Container(
      decoration: BoxDecoration(
        border: Border.all(color: const Color(0xFF6E6E6E)),
        borderRadius: BorderRadius.circular(5),
      ),
      child: Row(
        children: [
          const SizedBox(width: 10),
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF6E6E6E)),
            ),
            alignment: Alignment.center,
            child: const Text(
              '₹',
              style: TextStyle(color: Color(0xFF2E2E2E), fontSize: 18, fontWeight: FontWeight.w900),
            ),
          ),
          const Spacer(),
          Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(
              3,
              (i) => Container(
                width: 50.0 - i * 12,
                height: 3,
                margin: const EdgeInsets.symmetric(vertical: 3),
                color: const Color(0xFF8A8A8A),
              ),
            ),
          ),
          const SizedBox(width: 10),
        ],
      ),
    ),
  );
}

/// A small coin bank: lid with a slot, a front face with a ₹ emblem,
/// the coin's shadow on the lid and a burst of sparks at the slot.
class _BankPainter extends CustomPainter {
  final double y, burst, shadow, bump;
  _BankPainter(this.y, this.burst, this.shadow, this.bump);

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: 0.8);

    canvas.save();
    canvas.translate(cx, y + 110);
    canvas.scale(1 + 0.03 * bump, 1 - 0.05 * bump);
    canvas.translate(-cx, -(y + 110));

    // Front face
    final body = RRect.fromRectAndCorners(
      Rect.fromLTWH(cx - 85, y + 6, 170, 104),
      bottomLeft: const Radius.circular(22),
      bottomRight: const Radius.circular(22),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFF151515));
    canvas.drawRRect(body, stroke);
    // Emblem
    final em = Offset(cx, y + 62);
    canvas.drawCircle(em, 24, stroke..strokeWidth = 1.5);
    final tp = TextPainter(
      text: const TextSpan(
        text: '₹',
        style: TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.w900),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, em - Offset(tp.width / 2, tp.height / 2));

    // Lid
    final lid = RRect.fromRectAndRadius(
      Rect.fromCenter(center: Offset(cx, y + 6), width: 196, height: 26),
      const Radius.circular(13),
    );
    canvas.drawRRect(lid, Paint()..color = const Color(0xFF222222));
    canvas.drawRRect(lid, stroke..strokeWidth = 2);
    // Coin shadow on the lid while it falls
    if (shadow > 0) {
      canvas.drawOval(
        Rect.fromCenter(center: Offset(cx, y + 4), width: 40 + 60 * shadow, height: 8 + 6 * shadow),
        Paint()
          ..color = Colors.white.withValues(alpha: 0.22 * shadow)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
      );
    }
    // Slot
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(cx, y + 2), width: 110, height: 8),
        const Radius.circular(4),
      ),
      Paint()..color = Colors.black,
    );
    canvas.restore();

    // Sparks
    if (burst > 0 && burst < 1) {
      final a = 1 - burst;
      final spark = Paint()
        ..color = Colors.white.withValues(alpha: a)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      for (var i = 0; i < 9; i++) {
        final ang = math.pi + (i / 8) * math.pi; // upward half circle
        final r0 = 30 + 40 * burst, r1 = r0 + 10 * a + 4;
        final dir = Offset(math.cos(ang) * 1.6, math.sin(ang));
        canvas.drawLine(Offset(cx, y) + dir * r0, Offset(cx, y) + dir * r1, spark);
      }
    }
  }

  @override
  bool shouldRepaint(_BankPainter old) =>
      old.burst != burst || old.shadow != shadow || old.bump != bump;
}

class _AboveClip extends CustomClipper<Rect> {
  final double y;
  const _AboveClip(this.y);

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-200, -400, size.width + 200, y + 2);

  @override
  bool shouldReclip(_AboveClip old) => old.y != y;
}

class _BelowClip extends CustomClipper<Rect> {
  const _BelowClip();

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-400, 0, size.width + 400, size.height + 400);

  @override
  bool shouldReclip(_BelowClip old) => false;
}

/// Countertop card terminal: screen, keypad and contactless waves.
class _TerminalPainter extends CustomPainter {
  final double waves;
  final bool ok;
  _TerminalPainter({required this.waves, required this.ok});

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = Colors.white.withValues(alpha: 0.8);
    final body = RRect.fromRectAndRadius(
      const Rect.fromLTWH(70, 196, 140, 162),
      const Radius.circular(22),
    );
    canvas.drawRRect(body, Paint()..color = const Color(0xFF161616));
    canvas.drawRRect(body, stroke);
    final screen = RRect.fromRectAndRadius(
      const Rect.fromLTWH(86, 212, 108, 56),
      const Radius.circular(8),
    );
    canvas.drawRRect(screen, Paint()..color = ok ? const Color(0xFF262626) : Colors.black);
    canvas.drawRRect(
      screen,
      stroke
        ..strokeWidth = 1.2
        ..color = Colors.white30,
    );
    // Keypad
    final key = Paint()..color = const Color(0xFF2A2A2A);
    for (var r = 0; r < 3; r++) {
      for (var c = 0; c < 3; c++) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(92.0 + c * 34, 282.0 + r * 22, 28, 14),
            const Radius.circular(5),
          ),
          key,
        );
      }
    }
    // Contactless waves above the screen
    if (waves > 0 && waves < 1) {
      for (var i = 0; i < 3; i++) {
        final t = (waves * 1.6 - i * 0.25).clamp(0.0, 1.0);
        if (t <= 0 || t >= 1) continue;
        canvas.drawArc(
          Rect.fromCircle(center: const Offset(140, 214), radius: 16 + 34 * t),
          -2.4,
          1.66,
          false,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2
            ..strokeCap = StrokeCap.round
            ..color = Colors.white.withValues(alpha: 0.8 * (1 - t)),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_TerminalPainter old) => old.waves != waves || old.ok != ok;
}
