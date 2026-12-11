import 'dart:convert';

import 'package:get/get.dart';
import 'package:uuid/uuid.dart';

import '../core/format.dart';
import '../core/habits.dart';
import '../core/home_widget_sync.dart';
import '../core/reminders.dart';
import '../data/db.dart';
import '../data/models.dart';

const _uuid = Uuid();
String newId() => _uuid.v4();

class AppController extends GetxController {
  final _db = AppDb.instance;

  final expenses = <Expense>[].obs; // newest first
  final incomes = <Income>[].obs; // newest first
  final bills = <Bill>[].obs;
  final cards = <CreditCard>[].obs;
  final cardPayments = <CardPayment>[].obs;
  final goals = <Goal>[].obs;
  final wishlist = <WishItem>[].obs;
  final occasions = <Occasion>[].obs;
  final udhaar = <Udhaar>[].obs;
  final merchants = <String, Merchant>{}.obs;

  final onboarded = false.obs;
  final userName = ''.obs;
  final monthlyIncome = 0.0.obs;
  final monthlyBudget = 0.0.obs;
  final workHoursPerMonth = 176.0.obs;
  final regretThreshold = 300.0.obs;
  final cashNotes = <int, int>{}.obs; // denomination -> count
  final startedAt = DateTime.now().obs;

  /// Which entry animation plays after saving money (see money_animations.dart).
  final animStyle = 'jar'.obs;

  // Habit reminders (Settings → Reminders)
  final checkinOn = true.obs;
  final checkinMinute = (21 * 60).obs;
  final mealsOn = true.obs;
  final weeklyOn = true.obs;

  /// Shake the phone (inside the app) to open the Spend sheet.
  final shakeOn = true.obs;

  /// Days the user said "nothing spent" (count towards the logging streak).
  final nothingDays = <DateTime>{}.obs;

  /// A Scan & Pay that was opened but never logged.
  final pendingScan = Rxn<({String name, double amount, DateTime at})>();

  /// Last bank balance the user entered in the weekly catch-up.
  final lastBalance = Rxn<({double amount, DateTime at})>();

  /// Ticks every minute so time-based cards (wishlist timers, regret checks) refresh.
  final now = DateTime.now().obs;

  Future<void> load() async {
    final s = await _db.settings();
    onboarded.value = s['onboarded'] == '1';
    userName.value = s['name'] ?? '';
    monthlyIncome.value = double.tryParse(s['income'] ?? '') ?? 0;
    monthlyBudget.value = double.tryParse(s['budget'] ?? '') ?? 0;
    workHoursPerMonth.value = double.tryParse(s['workHours'] ?? '') ?? 176;
    regretThreshold.value = double.tryParse(s['regretThreshold'] ?? '') ?? 300;
    final style = s['animStyle'] ?? 'jar';
    animStyle.value = style == 'stack' ? 'printer' : style; // stacks was replaced
    startedAt.value = DateTime.fromMillisecondsSinceEpoch(
      int.tryParse(s['startedAt'] ?? '') ?? DateTime.now().millisecondsSinceEpoch,
    );
    checkinOn.value = s['checkinOn'] != '0';
    checkinMinute.value = int.tryParse(s['checkinMinute'] ?? '') ?? 21 * 60;
    mealsOn.value = s['mealsOn'] != '0';
    weeklyOn.value = s['weeklyOn'] != '0';
    shakeOn.value = s['shakeOn'] != '0';
    nothingDays.assignAll([
      for (final v in (jsonDecode(s['nothingDays'] ?? '[]') as List))
        DateTime.fromMillisecondsSinceEpoch(v as int),
    ]);
    if (s['pendingScan'] != null) {
      final m = jsonDecode(s['pendingScan']!) as Map<String, dynamic>;
      pendingScan.value = (
        name: m['name'] as String,
        amount: (m['amount'] as num).toDouble(),
        at: DateTime.fromMillisecondsSinceEpoch(m['at'] as int),
      );
    }
    if (s['lastBalance'] != null) {
      final m = jsonDecode(s['lastBalance']!) as Map<String, dynamic>;
      lastBalance.value = (
        amount: (m['amount'] as num).toDouble(),
        at: DateTime.fromMillisecondsSinceEpoch(m['at'] as int),
      );
    }
    if (s['cash'] != null) {
      final m = jsonDecode(s['cash']!) as Map<String, dynamic>;
      cashNotes.assignAll(m.map((k, v) => MapEntry(int.parse(k), v as int)));
    }

    expenses.assignAll((await _db.all('expenses', orderBy: 'date DESC')).map(Expense.fromMap));
    incomes.assignAll((await _db.all('incomes', orderBy: 'date DESC')).map(Income.fromMap));
    bills.assignAll((await _db.all('bills')).map(Bill.fromMap));
    cards.assignAll((await _db.all('cards', orderBy: 'addedAt')).map(CreditCard.fromMap));
    cardPayments.assignAll(
      (await _db.all('card_payments', orderBy: 'date DESC')).map(CardPayment.fromMap),
    );
    goals.assignAll((await _db.all('goals')).map(Goal.fromMap));
    wishlist.assignAll((await _db.all('wishlist', orderBy: 'addedAt DESC')).map(WishItem.fromMap));
    occasions.assignAll((await _db.all('occasions')).map(Occasion.fromMap));
    udhaar.assignAll((await _db.all('udhaar', orderBy: 'date DESC')).map(Udhaar.fromMap));
    merchants.assignAll({
      for (final m in (await _db.all('merchants')).map(Merchant.fromMap)) m.upiId: m,
    });
  }

  @override
  void onInit() {
    super.onInit();
    _tick();
  }

  void _tick() async {
    while (true) {
      await Future.delayed(const Duration(minutes: 1));
      final before = now.value;
      now.value = DateTime.now();
      if (now.value.day != before.day) {
        await runAutopay();
        syncReminders();
      }
    }
  }

  // ───────────────────────── Settings / onboarding ─────────────────────────

  Future<void> completeOnboarding({
    required String name,
    required double income,
    required double budget,
    required double hoursPerWeek,
  }) async {
    userName.value = name;
    monthlyIncome.value = income;
    monthlyBudget.value = budget;
    workHoursPerMonth.value = hoursPerWeek * 4.33;
    startedAt.value = DateTime.now();
    await _db.setSetting('name', name);
    await _db.setSetting('income', '$income');
    await _db.setSetting('budget', '$budget');
    await _db.setSetting('workHours', '${workHoursPerMonth.value}');
    await _db.setSetting('startedAt', '${startedAt.value.millisecondsSinceEpoch}');
    await _db.setSetting('onboarded', '1');
    onboarded.value = true;
    await askForReminders();
  }

  /// Asks once for notification permission (check-ins, bills, card dues).
  Future<void> askForReminders() async {
    final s = await _db.settings();
    if (s['askedNotif'] == '1') return;
    await _db.setSetting('askedNotif', '1');
    await Reminders.requestPermission();
    syncReminders();
  }

  Future<void> updateSettings({
    String? name,
    double? income,
    double? budget,
    double? workHours,
    double? threshold,
  }) async {
    if (name != null) {
      userName.value = name;
      await _db.setSetting('name', name);
    }
    if (income != null) {
      monthlyIncome.value = income;
      await _db.setSetting('income', '$income');
    }
    if (budget != null) {
      monthlyBudget.value = budget;
      await _db.setSetting('budget', '$budget');
    }
    if (workHours != null) {
      workHoursPerMonth.value = workHours;
      await _db.setSetting('workHours', '$workHours');
    }
    if (threshold != null) {
      regretThreshold.value = threshold;
      await _db.setSetting('regretThreshold', '$threshold');
    }
  }

  Future<void> setAnimStyle(String style) async {
    animStyle.value = style;
    await _db.setSetting('animStyle', style);
  }

  Future<void> setShake(bool on) async {
    shakeOn.value = on;
    await _db.setSetting('shakeOn', on ? '1' : '0');
  }

  Future<void> setHabits({bool? checkin, int? minute, bool? meals, bool? weekly}) async {
    if (checkin != null) {
      checkinOn.value = checkin;
      await _db.setSetting('checkinOn', checkin ? '1' : '0');
    }
    if (minute != null) {
      checkinMinute.value = minute;
      await _db.setSetting('checkinMinute', '$minute');
    }
    if (meals != null) {
      mealsOn.value = meals;
      await _db.setSetting('mealsOn', meals ? '1' : '0');
    }
    if (weekly != null) {
      weeklyOn.value = weekly;
      await _db.setSetting('weeklyOn', weekly ? '1' : '0');
    }
    syncReminders();
  }

  // ───────────────────────── Reminders & habits ─────────────────────────

  Future<void>? _syncing;
  bool _syncAgain = false;

  /// Re-plans every local notification from the current data. Calls made
  /// while a sync is running are folded into one more pass.
  Future<void> syncReminders() async {
    if (_syncing != null) {
      _syncAgain = true;
      return _syncing;
    }
    _syncing = () async {
      do {
        _syncAgain = false;
        await Reminders.sync(
          planReminders(
            now: DateTime.now(),
            bills: bills,
            cards: [for (final c in cards) (c, statusOf(c))],
            expenses: expenses,
            nothingDays: nothingDays,
            settings: HabitSettings(
              checkin: checkinOn.value,
              checkinMinute: checkinMinute.value,
              meals: mealsOn.value,
              weekly: weeklyOn.value,
            ),
            pendingScan: pendingScan.value,
          ),
        );
        await HomeWidgetSync.push(this);
      } while (_syncAgain);
    }();
    await _syncing;
    _syncing = null;
  }

  /// One-tap spends learned from what you log often.
  List<QuickAdd> get quickAdds => learnQuickAdds(expenses, now.value);

  /// Days in a row with something logged (or "nothing spent" marked).
  int get loggingStreakDays => loggingStreak(expenses.map((e) => e.date), nothingDays, now.value);

  bool get loggedToday {
    final t = dayStart(now.value);
    return nothingDays.contains(t) || expenses.any((e) => !e.date.isBefore(t));
  }

  Future<void> markNothingSpent([DateTime? day]) async {
    final d = dayStart(day ?? DateTime.now());
    nothingDays.add(d);
    final keep = nothingDays.where((x) => DateTime.now().difference(x).inDays < 400);
    await _db.setSetting(
      'nothingDays',
      jsonEncode([for (final x in keep) x.millisecondsSinceEpoch]),
    );
    now.value = DateTime.now();
    syncReminders();
  }

  Future<void> setPendingScan(String name, double amount) async {
    pendingScan.value = (name: name, amount: amount, at: DateTime.now());
    await _db.setSetting(
      'pendingScan',
      jsonEncode({'name': name, 'amount': amount, 'at': DateTime.now().millisecondsSinceEpoch}),
    );
    syncReminders();
  }

  Future<void> clearPendingScan() async {
    if (pendingScan.value == null) return;
    pendingScan.value = null;
    await _db.delete('settings', 'key', 'pendingScan');
    syncReminders();
  }

  // ── Weekly catch-up ──

  /// Bank balance we'd expect now, from the last balance you entered plus
  /// what was logged since (cash and card spends don't touch the bank).
  double? expectedBalance({bool salaryCame = false}) {
    final b = lastBalance.value;
    if (b == null) return null;
    final inc = incomes.where((i) => i.date.isAfter(b.at)).fold(0.0, (a, i) => a + i.amount);
    final out = expenses
        .where((e) => e.date.isAfter(b.at) && e.payMode != 'cash' && e.cardId == null)
        .fold(0.0, (a, e) => a + e.amount);
    final cardPaid = cardPayments
        .where((p) => p.date.isAfter(b.at))
        .fold(0.0, (a, p) => a + p.amount);
    return b.amount + inc + (salaryCame ? monthlyIncome.value : 0) - out - cardPaid;
  }

  Future<void> recordBalance(double amount) async {
    final at = DateTime.now();
    lastBalance.value = (amount: amount, at: at);
    await _db.setSetting(
      'lastBalance',
      jsonEncode({'amount': amount, 'at': at.millisecondsSinceEpoch}),
    );
  }

  // ───────────────────────── Safe to spend today ─────────────────────────

  bool _inMonth(DateTime d, DateTime ref) => d.year == ref.year && d.month == ref.month;

  /// Daily spending (occasion spends are kept out of the daily limit).
  Iterable<Expense> get _daily => expenses.where((e) => e.occasionId == null);

  double get spentToday {
    final today = dayStart(now.value);
    return _daily.where((e) => !e.date.isBefore(today)).fold(0.0, (a, e) => a + e.amount);
  }

  double get spentThisMonth =>
      _daily.where((e) => _inMonth(e.date, now.value)).fold(0.0, (a, e) => a + e.amount);

  int get daysInMonth => DateTime(now.value.year, now.value.month + 1, 0).day;
  int get daysLeftInclToday => daysInMonth - now.value.day + 1;

  /// Rollover maths: whatever is left of the month's budget (before today) is
  /// spread over the remaining days. Spend less today → tomorrow's limit grows.
  double get todayLimit {
    final spentBefore = spentThisMonth - spentToday;
    final remaining = monthlyBudget.value - spentBefore;
    if (remaining <= 0) return 0;
    return remaining / daysLeftInclToday;
  }

  double get leftToday => todayLimit - spentToday;

  double get leftRatio => todayLimit <= 0 ? 0 : (leftToday / todayLimit).clamp(0, 1).toDouble();

  /// What tomorrow's limit becomes if nothing else is spent today.
  double get tomorrowLimit {
    final daysAfter = daysLeftInclToday - 1;
    if (daysAfter <= 0) return 0;
    final rem = monthlyBudget.value - spentThisMonth;
    return rem <= 0 ? 0 : rem / daysAfter;
  }

  /// Projected unspent budget at month end at the current pace.
  double get projectedSavings {
    final day = now.value.day;
    final avg = spentThisMonth / day;
    final projected = spentThisMonth + avg * (daysInMonth - day);
    return monthlyBudget.value - projected;
  }

  // ───────────────────────── Work hours ─────────────────────────

  double get hourlyRate =>
      workHoursPerMonth.value <= 0 ? 0 : monthlyIncome.value / workHoursPerMonth.value;

  double workHours(double amount) => hourlyRate <= 0 ? 0 : amount / hourlyRate;

  // ───────────────────────── Streak ─────────────────────────

  bool _hasWantOn(DateTime day) {
    final s = dayStart(day), e = s.add(const Duration(days: 1));
    return expenses.any((x) => x.isWant && !x.date.isBefore(s) && x.date.isBefore(e));
  }

  /// Consecutive "no-spend" days (no 'want' purchases), counted back from today.
  int get noSpendStreak {
    var day = dayStart(now.value);
    final start = dayStart(startedAt.value);
    var streak = 0;
    // Today only counts once it's clean; if not, start from yesterday.
    if (_hasWantOn(day)) return 0;
    while (!day.isBefore(start)) {
      if (_hasWantOn(day)) break;
      streak++;
      day = day.subtract(const Duration(days: 1));
    }
    return streak;
  }

  // ───────────────────────── Expenses ─────────────────────────

  Future<Expense> addExpense({
    required double amount,
    required String categoryId,
    String note = '',
    String? merchant,
    String? upiId,
    bool isWant = false,
    String payMode = 'upi',
    String? occasionId,
    DateTime? date,
    String? cardId,
  }) async {
    final e = Expense(
      id: newId(),
      amount: amount,
      categoryId: categoryId,
      note: note.trim(),
      merchant: merchant,
      upiId: upiId,
      date: date ?? DateTime.now(),
      isWant: isWant,
      payMode: payMode,
      occasionId: occasionId,
      cardId: cardId,
    );
    await _db.upsert('expenses', e.toMap());
    expenses.insert(0, e);
    expenses.sort((a, b) => b.date.compareTo(a.date));
    if (upiId != null && upiId.isNotEmpty) {
      final m = Merchant(
        upiId: upiId,
        name: merchant ?? upiId,
        categoryId: categoryId,
        lastAmount: amount,
      );
      await _db.upsert('merchants', m.toMap());
      merchants[upiId] = m;
    }
    now.value = DateTime.now();
    if (upiId != null) await clearPendingScan();
    syncReminders();
    return e;
  }

  // ───────────────────────── Income ─────────────────────────

  Future<Income> addIncome({
    required double amount,
    String source = 'other',
    String note = '',
  }) async {
    final i = Income(
      id: newId(),
      amount: amount,
      source: source,
      note: note.trim(),
      date: DateTime.now(),
    );
    await _db.upsert('incomes', i.toMap());
    incomes.insert(0, i);
    now.value = DateTime.now();
    return i;
  }

  Future<void> deleteIncome(Income i) async {
    await _db.delete('incomes', 'id', i.id);
    incomes.removeWhere((x) => x.id == i.id);
  }

  Future<void> restoreIncome(Income i) async {
    await _db.upsert('incomes', i.toMap());
    incomes.add(i);
    incomes.sort((a, b) => b.date.compareTo(a.date));
  }

  /// Salary from settings + income logged this month.
  double get moneyInThisMonth => monthlyIncome.value + incomeThisMonth;

  double get incomeThisMonth =>
      incomes.where((i) => _inMonth(i.date, now.value)).fold(0.0, (a, i) => a + i.amount);

  /// Coins in the wallet this month: salary + extra income logged − everything spent.
  double get availableThisMonth =>
      monthlyIncome.value +
      incomeThisMonth -
      expenses.where((e) => _inMonth(e.date, now.value)).fold(0.0, (a, e) => a + e.amount);

  Future<void> deleteExpense(Expense e) async {
    await _db.delete('expenses', 'id', e.id);
    expenses.removeWhere((x) => x.id == e.id);
    syncReminders();
  }

  Future<void> restoreExpense(Expense e) async {
    await _db.upsert('expenses', e.toMap());
    expenses.add(e);
    expenses.sort((a, b) => b.date.compareTo(a.date));
  }

  /// Price memory: last time you paid for something with the same note/merchant.
  Expense? lastPaidFor(String text) {
    final q = text.trim().toLowerCase();
    if (q.length < 2) return null;
    for (final e in expenses) {
      if (e.note.toLowerCase() == q || (e.merchant ?? '').toLowerCase() == q) return e;
    }
    return null;
  }

  List<String> noteSuggestions(String text) {
    final q = text.trim().toLowerCase();
    if (q.isEmpty) return const [];
    final seen = <String>{};
    for (final e in expenses) {
      final n = e.note;
      if (n.isNotEmpty && n.toLowerCase().startsWith(q) && n.toLowerCase() != q) seen.add(n);
      if (seen.length >= 4) break;
    }
    return seen.toList();
  }

  // ───────────────────────── Regret check ─────────────────────────

  List<Expense> get pendingRegretChecks {
    final cutoff = now.value.subtract(const Duration(hours: 24));
    return expenses
        .where(
          (e) =>
              e.isWant &&
              e.regret == null &&
              e.amount >= regretThreshold.value &&
              e.date.isBefore(cutoff),
        )
        .take(3)
        .toList();
  }

  Future<void> answerRegret(Expense e, bool worthIt) async {
    final u = e.copyWith(regret: worthIt ? 1 : 0);
    await _db.upsert('expenses', u.toMap());
    final i = expenses.indexWhere((x) => x.id == e.id);
    if (i >= 0) expenses[i] = u;
  }

  double get regretTotalThisMonth => expenses
      .where((e) => e.regret == 0 && _inMonth(e.date, now.value))
      .fold(0.0, (a, e) => a + e.amount);

  double get worthItTotalThisMonth => expenses
      .where((e) => e.regret == 1 && _inMonth(e.date, now.value))
      .fold(0.0, (a, e) => a + e.amount);

  /// Category you regret most this month.
  Category? get topRegretCategory {
    final m = <String, double>{};
    for (final e in expenses.where((e) => e.regret == 0 && _inMonth(e.date, now.value))) {
      m[e.categoryId] = (m[e.categoryId] ?? 0) + e.amount;
    }
    if (m.isEmpty) return null;
    final top = m.entries.reduce((a, b) => a.value >= b.value ? a : b);
    return categoryById(top.key);
  }

  // ───────────────────────── Stats ─────────────────────────

  Map<Category, double> categoryTotalsThisMonth() {
    final m = <String, double>{};
    for (final e in expenses.where((e) => _inMonth(e.date, now.value))) {
      m[e.categoryId] = (m[e.categoryId] ?? 0) + e.amount;
    }
    final entries = m.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    return {for (final e in entries) categoryById(e.key): e.value};
  }

  /// Totals of the last 7 days (oldest first).
  List<double> last7Days() {
    final today = dayStart(now.value);
    return List.generate(7, (i) {
      final s = today.subtract(Duration(days: 6 - i)), e = s.add(const Duration(days: 1));
      return expenses
          .where((x) => !x.date.isBefore(s) && x.date.isBefore(e))
          .fold(0.0, (a, x) => a + x.amount);
    });
  }

  // ───────────────────────── Month analytics ─────────────────────────

  Iterable<Expense> _monthOf(DateTime ref) => expenses.where((e) => _inMonth(e.date, ref));

  /// Everything spent this month, occasion budgets included.
  double get totalSpentThisMonth => _monthOf(now.value).fold(0.0, (a, e) => a + e.amount);

  double get totalSpentLastMonth {
    final n = now.value;
    final last = DateTime(n.year, n.month - 1, 1);
    // Compare like for like: only up to the same day of the month.
    return _monthOf(last).where((e) => e.date.day <= n.day).fold(0.0, (a, e) => a + e.amount);
  }

  double get needsThisMonth =>
      _monthOf(now.value).where((e) => !e.isWant).fold(0.0, (a, e) => a + e.amount);

  double get avgPerDayThisMonth => totalSpentThisMonth / now.value.day;

  Expense? get biggestThisMonth {
    Expense? best;
    for (final e in _monthOf(now.value)) {
      if (best == null || e.amount > best.amount) best = e;
    }
    return best;
  }

  /// Spend per day of the current month (index 0 = 1st), up to today.
  List<double> dailyThisMonth() {
    final n = now.value;
    final out = List<double>.filled(n.day, 0);
    for (final e in _monthOf(n)) {
      out[e.date.day - 1] += e.amount;
    }
    return out;
  }

  Map<String, double> payModeTotalsThisMonth() {
    final m = <String, double>{'upi': 0, 'cash': 0, 'card': 0};
    for (final e in _monthOf(now.value)) {
      m[e.payMode] = (m[e.payMode] ?? 0) + e.amount;
    }
    return m;
  }

  double get wantsThisMonth => expenses
      .where((e) => e.isWant && _inMonth(e.date, now.value))
      .fold(0.0, (a, e) => a + e.amount);

  // ───────────────────────── Bills & EMIs ─────────────────────────

  Future<void> saveBill(Bill b) async {
    await _db.upsert('bills', b.toMap());
    final i = bills.indexWhere((x) => x.id == b.id);
    i >= 0 ? bills[i] = b : bills.add(b);
    syncReminders();
  }

  Future<void> deleteBill(Bill b) async {
    await _db.delete('bills', 'id', b.id);
    bills.removeWhere((x) => x.id == b.id);
    syncReminders();
  }

  /// Logs the payment as an expense and moves the bill to its next due date.
  Future<void> payBill(Bill b, {DateTime? date}) async {
    final card = b.cardId == null ? null : cardById(b.cardId!);
    await addExpense(
      amount: b.amount,
      categoryId: 'bills',
      note: b.isEmi ? '${b.name} EMI' : b.name,
      payMode: card != null ? 'card' : b.payMode,
      cardId: card?.id,
      date: date,
    );
    await saveBill(b.copyWith(paidCount: b.paidCount + 1));
  }

  /// Logs autopay bills and card autopays that fell due (including days the
  /// app wasn't opened). Returns what was logged, for a short message.
  Future<List<String>> runAutopay() async {
    final done = <String>[];
    final today = dayStart(DateTime.now());
    for (var b in bills.where((b) => b.autopay).toList()) {
      var guard = 0;
      while (!b.finished && !b.nextDue.isAfter(today) && guard++ < 24) {
        final due = b.nextDue;
        await payBill(b, date: DateTime(due.year, due.month, due.day, 9));
        b = bills.firstWhere((x) => x.id == b.id);
        done.add('${b.name} ${money(b.amount)}');
      }
    }
    for (final card in cards.where((c) => c.autopay != 'off')) {
      final s = statusOf(card);
      if (s.paid || today.isBefore(s.dueDate)) continue;
      final amt = card.autopay == 'min' ? s.minDue : s.billed;
      // Only once per statement.
      final already = cardPayments.any(
        (p) => p.cardId == card.id && p.auto && !p.date.isBefore(s.lastStatement),
      );
      if (already || amt <= 0) continue;
      await payCard(card, amt, auto: true, date: s.dueDate);
      done.add('${card.bank} card ${money(amt)}');
    }
    return done;
  }

  /// Marks this cycle as handled without logging any spend.
  Future<void> skipBill(Bill b) => saveBill(b.copyWith(paidCount: b.paidCount + 1));

  /// Active bills, soonest (or most overdue) first.
  List<Bill> get upcomingBills =>
      bills.where((b) => !b.finished).toList()..sort((a, b) => a.nextDue.compareTo(b.nextDue));

  /// Unpaid bills due before the end of this month (overdue included).
  List<Bill> get billsDueThisMonth {
    final n = now.value;
    final end = DateTime(n.year, n.month + 1, 1);
    return upcomingBills.where((b) => b.nextDue.isBefore(end)).toList();
  }

  double get billsDueThisMonthTotal => billsDueThisMonth.fold(0.0, (a, b) => a + b.amount);

  /// Average monthly cost of all active bills and EMIs.
  double get monthlyBillCommitment =>
      bills.where((b) => !b.finished).fold(0.0, (a, b) => a + b.amount / b.intervalMonths);

  // ───────────────────────── Credit cards ─────────────────────────

  CreditCard? cardById(String id) => cards.firstWhereOrNull((c) => c.id == id);

  CardStatus statusOf(CreditCard card) => cardStatus(card, expenses, cardPayments, now.value);

  List<Expense> spendsOn(CreditCard card) => expenses.where((e) => e.cardId == card.id).toList();

  Future<void> saveCard(CreditCard card) async {
    await _db.upsert('cards', card.toMap());
    final i = cards.indexWhere((x) => x.id == card.id);
    i >= 0 ? cards[i] = card : cards.add(card);
    syncReminders();
  }

  /// Removes the card and its payments; past spends stay (marked as card).
  Future<void> deleteCard(CreditCard card) async {
    await _db.delete('cards', 'id', card.id);
    await _db.delete('card_payments', 'cardId', card.id);
    cards.removeWhere((x) => x.id == card.id);
    cardPayments.removeWhere((p) => p.cardId == card.id);
    for (final b in bills.where((b) => b.cardId == card.id).toList()) {
      await saveBill(b.copyWith(cardId: () => null));
    }
    syncReminders();
  }

  /// Paying the card bill isn't a new expense (the spends were already
  /// counted), it just clears what you owe.
  Future<void> payCard(CreditCard card, double amount, {bool auto = false, DateTime? date}) async {
    final p = CardPayment(
      id: newId(),
      cardId: card.id,
      amount: amount,
      date: date ?? DateTime.now(),
      auto: auto,
    );
    await _db.upsert('card_payments', p.toMap());
    cardPayments.insert(0, p);
    now.value = DateTime.now();
    syncReminders();
  }

  Future<void> deleteCardPayment(CardPayment p) async {
    await _db.delete('card_payments', 'id', p.id);
    cardPayments.removeWhere((x) => x.id == p.id);
    now.value = DateTime.now();
    syncReminders();
  }

  double get cardOutstandingTotal => cards.fold(0.0, (a, c) => a + statusOf(c).outstanding);

  // ───────────────────────── Goals (jars) ─────────────────────────

  Future<void> addGoal(String name, String emoji, double target, int color) async {
    final g = Goal(id: newId(), name: name, emoji: emoji, target: target, color: color);
    await _db.upsert('goals', g.toMap());
    goals.add(g);
  }

  /// Returns true if this deposit completed the goal.
  Future<bool> depositToGoal(Goal g, double amount) async {
    final wasDone = g.progress >= 1;
    final u = g.copyWith(saved: (g.saved + amount).clamp(0, double.infinity).toDouble());
    await _db.upsert('goals', u.toMap());
    final i = goals.indexWhere((x) => x.id == g.id);
    if (i >= 0) goals[i] = u;
    return !wasDone && u.progress >= 1;
  }

  Future<void> deleteGoal(Goal g) async {
    await _db.delete('goals', 'id', g.id);
    goals.removeWhere((x) => x.id == g.id);
  }

  // ───────────────────────── Wishlist (cool-off) ─────────────────────────

  Future<void> addWish(String name, double price) async {
    final w = WishItem(id: newId(), name: name, price: price, addedAt: DateTime.now());
    await _db.upsert('wishlist', w.toMap());
    wishlist.insert(0, w);
  }

  Future<void> resolveWish(WishItem w, {required bool bought}) async {
    final u = w.copyWith(status: bought ? 'bought' : 'skipped');
    await _db.upsert('wishlist', u.toMap());
    final i = wishlist.indexWhere((x) => x.id == w.id);
    if (i >= 0) wishlist[i] = u;
    if (bought) {
      await addExpense(amount: w.price, categoryId: 'shopping', note: w.name, isWant: true);
    }
  }

  Future<void> deleteWish(WishItem w) async {
    await _db.delete('wishlist', 'id', w.id);
    wishlist.removeWhere((x) => x.id == w.id);
  }

  List<WishItem> get readyWishes => wishlist.where((w) => w.ready).toList();

  double get savedBySkipping =>
      wishlist.where((w) => w.status == 'skipped').fold(0.0, (a, w) => a + w.price);

  // ───────────────────────── Occasions ─────────────────────────

  Future<void> addOccasion(String name, String emoji, double budget) async {
    final o = Occasion(id: newId(), name: name, emoji: emoji, budget: budget);
    await _db.upsert('occasions', o.toMap());
    occasions.add(o);
  }

  Future<void> deleteOccasion(Occasion o) async {
    await _db.delete('occasions', 'id', o.id);
    occasions.removeWhere((x) => x.id == o.id);
  }

  double occasionSpent(Occasion o) =>
      expenses.where((e) => e.occasionId == o.id).fold(0.0, (a, e) => a + e.amount);

  // ───────────────────────── Udhaar ─────────────────────────

  Future<void> addUdhaar(String person, double amount, bool iOwe, String note) async {
    final u = Udhaar(
      id: newId(),
      person: person,
      amount: amount,
      iOwe: iOwe,
      note: note,
      date: DateTime.now(),
    );
    await _db.upsert('udhaar', u.toMap());
    udhaar.insert(0, u);
  }

  Future<void> settleUdhaar(Udhaar u) async {
    final s = u.copyWith(settled: true);
    await _db.upsert('udhaar', s.toMap());
    final i = udhaar.indexWhere((x) => x.id == u.id);
    if (i >= 0) udhaar[i] = s;
  }

  Future<void> deleteUdhaar(Udhaar u) async {
    await _db.delete('udhaar', 'id', u.id);
    udhaar.removeWhere((x) => x.id == u.id);
  }

  double get owedToMe =>
      udhaar.where((u) => !u.settled && !u.iOwe).fold(0.0, (a, u) => a + u.amount);
  double get iOweTotal =>
      udhaar.where((u) => !u.settled && u.iOwe).fold(0.0, (a, u) => a + u.amount);

  // ───────────────────────── Cash wallet ─────────────────────────

  static const denominations = [500, 200, 100, 50, 20, 10, 5, 2, 1];

  int get cashTotal => cashNotes.entries.fold(0, (a, e) => a + e.key * e.value);

  Future<void> setCash(int note, int count) async {
    cashNotes[note] = count < 0 ? 0 : count;
    await _db.setSetting('cash', jsonEncode(cashNotes.map((k, v) => MapEntry(k.toString(), v))));
  }

  // ───────────────────────── Backup ─────────────────────────

  Future<String> exportJson() async => jsonEncode(await _db.exportAll());

  Future<void> importJson(String json) async {
    await _db.importAll(jsonDecode(json) as Map<String, dynamic>);
    await load();
  }
}
