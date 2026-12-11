import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:quick_actions/quick_actions.dart';

import '../controllers/app_controller.dart';
import '../core/shake.dart';
import 'add_expense_sheet.dart';
import 'goals_screen.dart';
import 'home_screen.dart';
import 'more_screen.dart';
import 'notch_nav_bar.dart';
import 'scan_pay_screen.dart';
import 'stats_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;
  final c = Get.find<AppController>();
  late final _shake = ShakeListener(_onShake);
  Worker? _shakeSetting;

  @override
  void initState() {
    super.initState();
    _setupQuickActions();
    WidgetsBinding.instance.addObserver(this);
    _shakeSetting = ever<bool>(c.shakeOn, (_) => _syncShake());
    _syncShake();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _shakeSetting?.dispose();
    _shake.stop();
    super.dispose();
  }

  /// The sensor only runs while the app is open and the setting is on.
  void _syncShake() {
    final open =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed ||
        WidgetsBinding.instance.lifecycleState == null;
    c.shakeOn.value && open ? _shake.start() : _shake.stop();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _syncShake();

  /// Shake → Spend sheet, but only from the main screen (not over another
  /// sheet, dialog or screen).
  void _onShake() {
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    HapticFeedback.mediumImpact();
    showAddExpense(context);
  }

  /// Long-press the app icon → "Add expense" / "Scan & Pay".
  void _setupQuickActions() {
    const qa = QuickActions();
    qa.initialize((type) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (type == 'add') showAddExpense(context);
        if (type == 'income') showAddExpense(context, income: true);
        if (type == 'scan') Get.to(() => const ScanPayScreen());
      });
    });
    qa.setShortcutItems(const [
      ShortcutItem(type: 'scan', localizedTitle: 'Scan & Pay'),
      ShortcutItem(type: 'add', localizedTitle: 'Add expense'),
      ShortcutItem(type: 'income', localizedTitle: 'Add income'),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    const pages = [HomeScreen(), StatsScreen(), GoalsScreen(), MoreScreen()];
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _tab = 0);
      },
      child: Scaffold(
        extendBody: true,
        body: IndexedStack(index: _tab, children: pages),
        bottomNavigationBar: NotchNavBar(
          currentIndex: _tab,
          onTap: (i) {
            if (i == _tab) return;
            HapticFeedback.selectionClick();
            setState(() => _tab = i);
          },
          items: const [
            NotchNavItem(
              icon: Icons.space_dashboard_outlined,
              activeIcon: Icons.space_dashboard_rounded,
              label: 'Home',
            ),
            NotchNavItem(
              icon: Icons.insights_outlined,
              activeIcon: Icons.insights_rounded,
              label: 'Stats',
            ),
            NotchNavItem(
              icon: Icons.savings_outlined,
              activeIcon: Icons.savings_rounded,
              label: 'Jars',
            ),
            NotchNavItem(
              icon: Icons.grid_view_outlined,
              activeIcon: Icons.grid_view_rounded,
              label: 'More',
            ),
          ],
        ),
      ),
    );
  }
}
