import '../data/models.dart';
import 'format.dart';
import 'reminders.dart';

/// A one-tap spend the app learned from history ("Tea ₹20").
class QuickAdd {
  final String note;
  final double amount;
  final String categoryId;
  final int count;
  const QuickAdd(this.note, this.amount, this.categoryId, this.count);
}

/// Spends repeated at least twice in the last 60 days (same note, amount and
/// category), most frequent first.
List<QuickAdd> learnQuickAdds(Iterable<Expense> expenses, DateTime now, {int max = 6}) {
  final since = now.subtract(const Duration(days: 60));
  final counts = <String, (Expense, int)>{};
  for (final e in expenses) {
    if (e.date.isBefore(since) || e.categoryId == 'bills' || e.cardId != null) continue;
    final note = e.note.trim().isNotEmpty ? e.note.trim() : (e.merchant ?? '').trim();
    if (note.isEmpty) continue;
    final key = '${note.toLowerCase()}|${e.amount}|${e.categoryId}';
    final prev = counts[key];
    counts[key] = (prev?.$1 ?? e, (prev?.$2 ?? 0) + 1);
  }
  final list =
      [
        for (final (e, n) in counts.values)
          if (n >= 2)
            QuickAdd(
              e.note.trim().isNotEmpty ? e.note.trim() : e.merchant!.trim(),
              e.amount,
              e.categoryId,
              n,
            ),
      ]..sort((a, b) {
        final c = b.count.compareTo(a.count);
        return c != 0 ? c : a.amount.compareTo(b.amount);
      });
  return list.take(max).toList();
}

/// A meal you usually log around the same time ("Lunch at 1:10 PM, ₹150").
class MealHabit {
  final String label; // Breakfast | Lunch | Dinner
  final int minute; // typical minute of the day
  final double amount;
  final String note;
  const MealHabit(this.label, this.minute, this.amount, this.note);

  /// Window of the day this meal belongs to.
  static const windows = {'Breakfast': (7, 11), 'Lunch': (11, 16), 'Dinner': (19, 23)};
}

/// Meals logged on at least 5 different days in the last 30 days.
List<MealHabit> learnMeals(Iterable<Expense> expenses, DateTime now) {
  final since = now.subtract(const Duration(days: 30));
  final out = <MealHabit>[];
  for (final MapEntry(key: label, value: (from, to)) in MealHabit.windows.entries) {
    final hits = expenses
        .where(
          (e) =>
              e.categoryId == 'food' &&
              e.date.isAfter(since) &&
              e.date.hour >= from &&
              e.date.hour < to,
        )
        .toList();
    final days = hits.map((e) => dayStart(e.date)).toSet();
    if (days.length < 5) continue;
    final minutes = hits.map((e) => e.date.hour * 60 + e.date.minute).toList()..sort();
    final amounts = hits.map((e) => e.amount).toList()..sort();
    final notes = <String, int>{};
    for (final e in hits) {
      if (e.note.trim().isNotEmpty) notes.update(e.note.trim(), (n) => n + 1, ifAbsent: () => 1);
    }
    final note = notes.isEmpty
        ? label
        : (notes.entries.toList()..sort((a, b) => b.value.compareTo(a.value))).first.key;
    out.add(MealHabit(label, minutes[minutes.length ~/ 2], amounts[amounts.length ~/ 2], note));
  }
  return out;
}

/// Consecutive days with at least one spend logged or "nothing spent"
/// marked, counted back from today (today counts only once it's logged).
int loggingStreak(Iterable<DateTime> spendDates, Set<DateTime> nothingDays, DateTime now) {
  final logged = {for (final d in spendDates) dayStart(d), ...nothingDays.map(dayStart)};
  var day = dayStart(now);
  if (!logged.contains(day)) day = day.subtract(const Duration(days: 1));
  var n = 0;
  while (logged.contains(day)) {
    n++;
    day = DateTime(day.year, day.month, day.day - 1);
  }
  return n;
}

String _time(int minute) {
  final h = minute ~/ 60, m = minute % 60;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return '$h12${m == 0 ? '' : ':${m.toString().padLeft(2, '0')}'} ${h < 12 ? 'AM' : 'PM'}';
}

String timeOfDay(int minute) => _time(minute);

/// Settings that shape the reminder plan.
class HabitSettings {
  final bool checkin;
  final int checkinMinute; // minute of the day, e.g. 21 * 60
  final bool meals;
  final bool weekly;
  const HabitSettings({
    this.checkin = true,
    this.checkinMinute = 21 * 60,
    this.meals = true,
    this.weekly = true,
  });
}

/// Everything the app should remind about, as one list. IDs: bills 0–39,
/// cards 40–59, check-in 60–66, meals 70–78, unfinished scan 80, weekly 81.
List<Reminder> planReminders({
  required DateTime now,
  required List<Bill> bills,
  required List<(CreditCard, CardStatus)> cards,
  required List<Expense> expenses,
  required Set<DateTime> nothingDays,
  required HabitSettings settings,
  ({String name, double amount, DateTime at})? pendingScan,
}) {
  final out = <Reminder>[];
  final today = dayStart(now);
  DateTime at(DateTime d, int minute) =>
      DateTime(d.year, d.month, d.day, minute ~/ 60, minute % 60);
  const nine = 9 * 60;

  // ── Bills & EMIs ──
  final active = bills.where((b) => !b.finished).toList()
    ..sort((a, b) => a.nextDue.compareTo(b.nextDue));
  for (final (i, b) in active.take(20).indexed) {
    final due = b.nextDue;
    final label = '${b.name}${b.isEmi ? ' EMI' : ''}';
    final dueAt = at(due, nine);
    if (b.autopay) {
      // Autopay: just a heads-up the day before.
      final t = dueAt.subtract(const Duration(days: 1));
      out.add(
        Reminder(
          id: i * 2,
          at: t,
          title: '$label autopays tomorrow',
          body: '${money(b.amount)} will be logged on ${shortDate(due)}. Keep the balance ready.',
          payload: 'bills',
        ),
      );
      continue;
    }
    if (!dueAt.isAfter(now)) {
      out.add(
        Reminder(
          id: i * 2,
          at: at(today.add(const Duration(days: 1)), nine),
          title: '$label is overdue',
          body: '${money(b.amount)} was due on ${shortDate(due)}. Tap to mark it paid.',
          payload: 'bills',
          category: Reminders.billActions,
        ),
      );
      continue;
    }
    if (b.remindDays > 0) {
      final when = b.remindDays == 1 ? 'tomorrow' : 'in ${b.remindDays} days';
      out.add(
        Reminder(
          id: i * 2,
          at: dueAt.subtract(Duration(days: b.remindDays)),
          title: '$label due $when',
          body: '${money(b.amount)} on ${shortDate(due)}',
          payload: 'bills',
        ),
      );
    }
    out.add(
      Reminder(
        id: i * 2 + 1,
        at: dueAt,
        title: '$label is due today',
        body: '${money(b.amount)} · tap to mark it paid',
        payload: 'bills',
        category: Reminders.billActions,
      ),
    );
  }

  // ── Credit cards ──
  for (final (i, (card, s)) in cards.take(6).indexed) {
    final base = 40 + i * 3;
    final payload = 'card:${card.id}';
    // Bill generated (next statement date, 10 AM)
    out.add(
      Reminder(
        id: base,
        at: at(s.nextStatement, 10 * 60),
        title: '${card.bank} bill generated',
        body:
            'Spends this cycle: ${money(s.unbilled)}. Due on ${shortDate(card.dueAfter(s.nextStatement))}.',
        payload: payload,
      ),
    );
    if (s.paid) continue;
    final dueAt = at(s.dueDate, nine);
    final auto = card.autopay != 'off';
    if (s.overdue) {
      out.add(
        Reminder(
          id: base + 1,
          at: at(today.add(const Duration(days: 1)), nine),
          title: '${card.bank} bill is overdue',
          body:
              '${money(s.billed)} was due on ${shortDate(s.dueDate)}. Late fees and ~${money(s.interestIfCarried)} interest may apply.',
          payload: payload,
        ),
      );
      continue;
    }
    if (card.remindDays > 0) {
      final when = card.remindDays == 1 ? 'tomorrow' : 'in ${card.remindDays} days';
      out.add(
        Reminder(
          id: base + 1,
          at: dueAt.subtract(Duration(days: card.remindDays)),
          title: '${card.bank} card bill due $when',
          body: auto
              ? 'Autopay (${card.autopayLabel.toLowerCase()}) on ${shortDate(s.dueDate)}. Keep ${money(card.autopay == 'min' ? s.minDue : s.billed)} in your account.'
              : 'Total ${money(s.billed)} · minimum ${money(s.minDue)}. Pay in full to avoid interest.',
          payload: payload,
        ),
      );
    }
    out.add(
      Reminder(
        id: base + 2,
        at: dueAt,
        title: auto ? '${card.bank} autopay today' : '${card.bank} card bill due today',
        body: auto
            ? '${money(card.autopay == 'min' ? s.minDue : s.billed)} will be debited today.'
            : 'Pay ${money(s.billed)} today to avoid ~${money(s.interestIfCarried)} interest.',
        payload: payload,
        category: auto ? null : Reminders.billActions,
      ),
    );
  }

  final loggedToday = expenses.any((e) => !e.date.isBefore(today)) || nothingDays.contains(today);

  // ── Evening check-in (next 7 days) ──
  if (settings.checkin) {
    final spentToday = expenses
        .where((e) => !e.date.isBefore(today))
        .fold(0.0, (a, e) => a + e.amount);
    final recent = expenses.any((e) => now.difference(e.date).inMinutes.abs() < 180);
    for (var d = 0; d < 7; d++) {
      final day = today.add(Duration(days: d));
      if (d == 0 && (recent || nothingDays.contains(today))) continue;
      out.add(
        Reminder(
          id: 60 + d,
          at: at(day, settings.checkinMinute),
          title: 'Spent anything today?',
          body: d == 0 && loggedToday
              ? "You've logged ${money(spentToday)} so far. Anything else?"
              : 'Take 10 seconds to log it, or tell us nothing was spent.',
          payload: 'checkin',
          category: Reminders.checkinActions,
        ),
      );
    }
  }

  // ── Meal nudges (next 3 days) ──
  if (settings.meals) {
    final meals = learnMeals(expenses, now);
    for (final (m, meal) in meals.indexed) {
      final (from, to) = MealHabit.windows[meal.label]!;
      final loggedMealToday = expenses.any(
        (e) =>
            e.categoryId == 'food' &&
            !e.date.isBefore(today) &&
            e.date.hour >= from &&
            e.date.hour < to,
      );
      for (var d = 0; d < 3; d++) {
        if (d == 0 && loggedMealToday) continue;
        out.add(
          Reminder(
            id: 70 + m * 3 + d,
            at: at(today.add(Duration(days: d)), meal.minute + 90),
            title: '${meal.label} today?',
            body:
                'You usually log ${meal.note} around ${_time(meal.minute)}. Tap to log ${money(meal.amount)}.',
            payload: 'meal:food:${meal.amount}:${meal.note}',
            category: Reminders.logActions,
          ),
        );
      }
    }
  }

  // ── Unfinished Scan & Pay ──
  if (pendingScan != null) {
    out.add(
      Reminder(
        id: 80,
        at: pendingScan.at.add(const Duration(minutes: 10)),
        title: 'Did you pay ${pendingScan.name}?',
        body: pendingScan.amount > 0
            ? 'You scanned to pay ${money(pendingScan.amount)} but didn\'t log it. Tap to add it.'
            : 'You scanned a QR but didn\'t log the payment. Tap to add it.',
        payload: 'scan',
      ),
    );
  }

  // ── Weekly catch-up: Sunday 7 PM ──
  if (settings.weekly) {
    var sunday = today.add(Duration(days: (DateTime.sunday - today.weekday) % 7));
    if (!at(sunday, 19 * 60).isAfter(now)) sunday = sunday.add(const Duration(days: 7));
    final weekAgo = today.subtract(const Duration(days: 6));
    final week = expenses.where((e) => !e.date.isBefore(weekAgo)).toList();
    out.add(
      Reminder(
        id: 81,
        at: at(sunday, 19 * 60),
        title: 'Weekly catch-up',
        body: week.isEmpty
            ? 'Check your bank balance to find spends you missed this week.'
            : '${week.length} spends logged this week. Check your balance to catch anything missed.',
        payload: 'weekly',
      ),
    );
  }
  return out;
}
