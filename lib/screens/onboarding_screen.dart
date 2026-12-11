import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:get/get.dart';

import '../controllers/app_controller.dart';
import '../core/format.dart';
import '../core/money_animations.dart';
import '../core/icons.dart';
import '../core/theme.dart';
import '../core/widgets.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  bool _intro = true;
  final _page = PageController();
  int _index = 0;
  final _name = TextEditingController();
  final _income = TextEditingController();
  final _budget = TextEditingController();
  final _hours = TextEditingController(text: '45');

  double get income => double.tryParse(_income.text) ?? 0;
  double get budget => double.tryParse(_budget.text) ?? 0;
  double get hours => double.tryParse(_hours.text) ?? 0;

  bool get canNext => switch (_index) {
    0 => _name.text.trim().isNotEmpty,
    1 => income > 0 && budget > 0,
    _ => hours > 0,
  };

  void _back() {
    FocusScope.of(context).unfocus();
    if (_index == 0) {
      setState(() => _intro = true);
    } else {
      _page.previousPage(duration: 400.ms, curve: Curves.easeOutCubic);
    }
  }

  void _next() async {
    FocusScope.of(context).unfocus();
    if (_index < 2) {
      _page.nextPage(duration: 500.ms, curve: Curves.easeOutCubic);
    } else {
      await Get.find<AppController>().completeOnboarding(
        name: _name.text.trim(),
        income: income,
        budget: budget,
        hoursPerWeek: hours,
      );
    }
  }

  @override
  void dispose() {
    _page.dispose();
    for (final t in [_name, _income, _budget, _hours]) {
      t.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: 450.ms,
      child: _intro
          ? IntroPager(key: const ValueKey('intro'), onDone: () => setState(() => _intro = false))
          : _setup(),
    );
  }

  Widget _setup() {
    return Scaffold(
      key: const ValueKey('setup'),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 24, 24),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(onPressed: _back, icon: const Icon(Icons.arrow_back_rounded)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Row(
                      children: List.generate(
                        3,
                        (i) => Expanded(
                          child: AnimatedContainer(
                            duration: 300.ms,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: i <= _index ? AppColors.primary : AppColors.surface2,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: PageView(
                    controller: _page,
                    physics: const NeverScrollableScrollPhysics(),
                    onPageChanged: (i) => setState(() => _index = i),
                    children: [_namePage(), _moneyPage(), _hoursPage()],
                  ),
                ),
              ),
              GradientButton(
                label: _index == 2 ? "Let's go" : 'Continue',
                onTap: canNext ? _next : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _question(IconData icon, String title, String sub, List<Widget> fields) =>
      SingleChildScrollView(
        padding: const EdgeInsets.only(top: 36),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IconBadge(icon, size: 60),
            const SizedBox(height: 16),
            Text(title, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            Text(sub, style: const TextStyle(color: AppColors.muted, height: 1.4)),
            const SizedBox(height: 28),
            ...fields,
          ],
        ),
      );

  Widget _field(TextEditingController c, String label, {bool number = false, String? prefix}) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: TextField(
          controller: c,
          onChanged: (_) => setState(() {}),
          keyboardType: number ? TextInputType.number : TextInputType.name,
          inputFormatters: number ? [FilteringTextInputFormatter.digitsOnly] : null,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          decoration: InputDecoration(labelText: label, prefixText: prefix),
        ),
      );

  Widget _namePage() => _question(
    Icons.waving_hand_outlined,
    "What should we call you?",
    'Just your first name — it stays on this phone.',
    [_field(_name, 'Your name')],
  );

  Widget _moneyPage() {
    final save = income - budget;
    return _question(
      Icons.account_balance_wallet_outlined,
      'Your monthly money',
      'Your budget is what you want to spend on daily life (food, travel, shopping…). Fixed bills like rent can stay outside it.',
      [
        _field(_income, 'Monthly income', number: true, prefix: '₹ '),
        _field(_budget, 'Monthly spending budget', number: true, prefix: '₹ '),
        if (income > 0 && budget > 0)
          GlassCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '≈ ${money(budget / 30)} per day',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 4),
                Text(
                  save >= 0
                      ? 'You could save ${money(save)} every month'
                      : 'Budget is higher than income',
                  style: TextStyle(color: save >= 0 ? AppColors.good : AppColors.warn),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _hoursPage() {
    final rate = hours > 0 ? income / (hours * 4.33) : 0;
    return _question(
      Icons.schedule_rounded,
      'How many hours do you work per week?',
      "We'll show every expense as hours of your life. It's eye-opening.",
      [
        _field(_hours, 'Hours per week', number: true),
        if (rate > 0)
          GlassCard(
            child: Text(
              'You earn ≈ ${money(rate)} per hour.\nA ₹500 dinner = ${hoursLabel(500 / rate)}',
              style: const TextStyle(fontSize: 14, height: 1.5, fontWeight: FontWeight.w600),
            ),
          ),
      ],
    );
  }
}

// ───────────────────────── Intro slides ─────────────────────────

class _Slide {
  final String style;
  final bool income;
  final double amount, before, after, capacity;
  final String kicker, title, body;
  const _Slide({
    required this.style,
    required this.income,
    required this.amount,
    required this.before,
    required this.after,
    required this.capacity,
    required this.kicker,
    required this.title,
    required this.body,
  });
}

const _slides = [
  _Slide(
    style: 'jar',
    income: true,
    amount: 4500,
    before: 8000,
    after: 12500,
    capacity: 20000,
    kicker: 'WELCOME TO KAASUWISE · காசுவைஸ்',
    title: 'Every rupee,\nin its place.',
    body: 'Your money becomes coins in a jar. Watch it fill when you earn and drop when you spend.',
  ),
  _Slide(
    style: 'printer',
    income: false,
    amount: 240,
    before: 12500,
    after: 12260,
    capacity: 20000,
    kicker: 'ONE-TAP LOGGING',
    title: 'Log a spend\nin a second.',
    body:
        'Your usual chai or auto ride becomes a one-tap button. A gentle evening check-in catches the rest.',
  ),
  _Slide(
    style: 'card',
    income: false,
    amount: 1899,
    before: 12260,
    after: 10361,
    capacity: 20000,
    kicker: 'CARDS, BILLS & EMIS',
    title: 'Never miss\na due date.',
    body:
        'Bill dates, dues and interest for every card. Rent, EMIs and subscriptions, with reminders and autopay.',
  ),
  _Slide(
    style: 'flip',
    income: true,
    amount: 500,
    before: 10361,
    after: 10861,
    capacity: 20000,
    kicker: 'PRIVATE BY DESIGN',
    title: 'Stays on\nyour phone.',
    body: 'No account, no bank login, no servers. Everything is saved on this phone only.',
  ),
];

/// Full-screen portrait intro: each slide plays one of the entry animations
/// on a loop, fading into the text below it.
class IntroPager extends StatefulWidget {
  final VoidCallback onDone;
  final int initialPage;
  const IntroPager({super.key, required this.onDone, this.initialPage = 0});

  @override
  State<IntroPager> createState() => _IntroPagerState();
}

class _IntroPagerState extends State<IntroPager> {
  late final _pc = PageController(initialPage: widget.initialPage);
  late int _i = widget.initialPage;

  @override
  void dispose() {
    _pc.dispose();
    super.dispose();
  }

  void _next() {
    HapticFeedback.selectionClick();
    if (_i == _slides.length - 1) {
      widget.onDone();
    } else {
      _pc.nextPage(duration: 500.ms, curve: Curves.easeOutCubic);
    }
  }

  @override
  Widget build(BuildContext context) {
    final last = _i == _slides.length - 1;
    return Scaffold(
      body: Stack(
        children: [
          PageView.builder(
            controller: _pc,
            itemCount: _slides.length,
            onPageChanged: (i) => setState(() => _i = i),
            itemBuilder: (_, i) => _IntroSlide(_slides[i], active: i == _i),
          ),
          // Skip
          SafeArea(
            child: Align(
              alignment: Alignment.topRight,
              child: AnimatedOpacity(
                duration: 250.ms,
                opacity: last ? 0 : 1,
                child: TextButton(
                  onPressed: last ? null : widget.onDone,
                  child: const Text('Skip', style: TextStyle(color: AppColors.muted)),
                ),
              ),
            ),
          ),
          // Dots + button
          Positioned(
            left: 24,
            right: 24,
            bottom: 0,
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        for (var d = 0; d < _slides.length; d++)
                          AnimatedContainer(
                            duration: 300.ms,
                            width: d == _i ? 22 : 6,
                            height: 6,
                            margin: const EdgeInsets.symmetric(horizontal: 3),
                            decoration: BoxDecoration(
                              color: d == _i ? AppColors.primary : Colors.white24,
                              borderRadius: BorderRadius.circular(3),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    GradientButton(
                      label: last ? 'Get started' : 'Next',
                      icon: last ? Icons.arrow_forward_rounded : null,
                      onTap: _next,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _IntroSlide extends StatefulWidget {
  final _Slide s;
  final bool active;
  const _IntroSlide(this.s, {required this.active});

  @override
  State<_IntroSlide> createState() => _IntroSlideState();
}

class _IntroSlideState extends State<_IntroSlide> with SingleTickerProviderStateMixin {
  // 2.3 s of animation, then a pause before it plays again.
  late final _c = AnimationController(vsync: this, duration: 3600.ms);
  late final _anim = CurvedAnimation(parent: _c, curve: const Interval(0, 0.64));

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat();
  }

  @override
  void didUpdateWidget(_IntroSlide old) {
    super.didUpdateWidget(old);
    if (widget.active && !old.active) {
      _c
        ..reset()
        ..repeat();
    } else if (!widget.active && old.active) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _anim.dispose();
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.s;
    return LayoutBuilder(
      builder: (context, box) {
        final top = MediaQuery.of(context).padding.top + 36;
        final stageH = box.maxHeight * 0.56;
        return Stack(
          children: [
            // Soft spotlight behind the scene
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              height: stageH,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: RadialGradient(
                    center: Alignment(0, 0.1),
                    radius: 0.75,
                    colors: [Color(0xFF1C1C1C), Colors.black],
                  ),
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: top,
              height: stageH - top,
              child: ClipRect(
                child: FittedBox(
                  child: SizedBox.fromSize(
                    size: MoneyScene.stage,
                    child: MoneyScene(
                      animation: _anim,
                      style: s.style,
                      income: s.income,
                      amount: s.amount,
                      before: s.before,
                      after: s.after,
                      capacity: s.capacity,
                      card: s.style == 'card'
                          ? (bank: 'KaasuWise', last4: '4021', network: 'rupay', holder: '')
                          : null,
                    ),
                  ),
                ),
              ),
            ),
            // The scene fades to black just above the text.
            Positioned(
              left: 0,
              right: 0,
              top: stageH - 150,
              height: 151,
              child: const IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x00000000), Color(0xB3000000), Colors.black],
                      stops: [0, 0.55, 1],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              left: 28,
              right: 28,
              top: stageH + 6,
              child:
                  Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.kicker,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 10,
                              letterSpacing: 2.2,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            s.title,
                            style: const TextStyle(
                              fontSize: 32,
                              height: 1.08,
                              fontWeight: FontWeight.w900,
                              letterSpacing: -1,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            s.body,
                            style: const TextStyle(
                              color: AppColors.muted,
                              fontSize: 13,
                              height: 1.45,
                            ),
                          ),
                        ],
                      )
                      .animate(target: widget.active ? 1 : 0)
                      .fadeIn(duration: 500.ms, curve: Curves.easeOut)
                      .slideY(begin: 0.15, end: 0, duration: 500.ms, curve: Curves.easeOutCubic),
            ),
          ],
        );
      },
    );
  }
}
