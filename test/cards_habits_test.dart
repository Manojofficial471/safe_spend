import 'package:flutter_test/flutter_test.dart';
import 'package:safe_spend/core/habits.dart';
import 'package:safe_spend/data/models.dart';

Expense spend(
  double amount,
  DateTime date, {
  String? card,
  String note = '',
  String cat = 'food',
}) => Expense(
  id: '${date.millisecondsSinceEpoch}$amount$note',
  amount: amount,
  categoryId: cat,
  note: note,
  date: date,
  isWant: false,
  payMode: card == null ? 'upi' : 'card',
  cardId: card,
);

void main() {
  final card = CreditCard(
    id: 'k',
    bank: 'HDFC',
    last4: '1234',
    network: 'visa',
    limit: 100000,
    statementDay: 5,
    dueDay: 25,
    interestRate: 3.5,
    addedAt: DateTime(2026, 1, 1),
  );

  group('credit card cycle', () {
    test('statement, cycle start and due dates', () {
      final now = DateTime(2026, 12, 11);
      expect(card.lastStatement(now), DateTime(2026, 12, 5));
      expect(card.nextStatement(now), DateTime(2027, 1, 5));
      expect(card.dueAfter(DateTime(2026, 12, 5)), DateTime(2026, 12, 25));
      expect(card.cycleStartDay, 6);
      // Before this month's bill date → last month's bill.
      expect(card.lastStatement(DateTime(2026, 12, 3)), DateTime(2026, 11, 5));
    });

    test('due day before the bill day falls in the next month', () {
      final k = CreditCard(
        id: 'x',
        bank: 'A',
        last4: '',
        network: 'visa',
        limit: 1000,
        statementDay: 20,
        dueDay: 8,
        addedAt: DateTime(2026),
      );
      expect(k.dueAfter(DateTime(2026, 12, 20)), DateTime(2027, 1, 8));
    });

    test('billed vs unbilled, payments clear the bill first', () {
      final now = DateTime(2026, 12, 11);
      final spends = [
        spend(3000, DateTime(2026, 11, 20, 14), card: 'k'), // billed on 5 Dec
        spend(1000, DateTime(2026, 12, 5, 21), card: 'k'), // bill day counts as billed
        spend(500, DateTime(2026, 12, 8), card: 'k'), // unbilled
        spend(999, DateTime(2026, 12, 8)), // not on the card
      ];
      var s = cardStatus(card, spends, const [], now);
      expect(s.billed, 4000);
      expect(s.unbilled, 500);
      expect(s.outstanding, 4500);
      expect(s.available, 95500);
      expect(s.minDue, 200);
      expect(s.interestIfCarried, 140);
      expect(s.overdue, isFalse);

      final paid = [CardPayment(id: 'p', cardId: 'k', amount: 4200, date: now)];
      s = cardStatus(card, spends, paid, now);
      expect(s.billed, 0);
      expect(s.paid, isTrue);
      expect(s.unbilled, 300);

      // Past the due date with the bill unpaid.
      s = cardStatus(card, spends, const [], DateTime(2026, 12, 27));
      expect(s.overdue, isTrue);
    });
  });

  group('habits', () {
    test('quick adds need at least two identical spends', () {
      final now = DateTime(2026, 12, 11);
      final list = learnQuickAdds([
        spend(20, now.subtract(const Duration(days: 1)), note: 'Tea'),
        spend(20, now.subtract(const Duration(days: 2)), note: 'Tea'),
        spend(20, now.subtract(const Duration(days: 3)), note: 'Tea'),
        spend(60, now.subtract(const Duration(days: 1)), note: 'Auto', cat: 'travel'),
        spend(60, now.subtract(const Duration(days: 4)), note: 'auto', cat: 'travel'),
        spend(300, now.subtract(const Duration(days: 1)), note: 'Dinner'),
      ], now);
      expect(list.map((q) => q.note), ['Tea', 'Auto']);
      expect(list.first.count, 3);
    });

    test('logging streak counts back from today or yesterday', () {
      final now = DateTime(2026, 12, 11, 20);
      final dates = [DateTime(2026, 12, 10, 9), DateTime(2026, 12, 9, 13)];
      expect(loggingStreak(dates, {DateTime(2026, 12, 8)}, now), 3); // today not logged yet
      expect(loggingStreak([...dates, now], {}, now), 3);
      expect(loggingStreak([DateTime(2026, 12, 1)], {}, now), 0);
    });

    test('lunch habit is learned after 5 days', () {
      final now = DateTime(2026, 12, 11, 10);
      final meals = learnMeals([
        for (var d = 1; d <= 6; d++)
          spend(150, DateTime(2026, 12, 11 - d, 13, d.isEven ? 0 : 20), note: 'Lunch'),
      ], now);
      expect(meals.single.label, 'Lunch');
      expect(meals.single.amount, 150);
      expect(meals.single.minute ~/ 60, 13);
    });
  });

  group('reminder plan', () {
    test('check-in skips today when already logged recently; cards and bills planned', () {
      final now = DateTime(2026, 12, 11, 18);
      final plan = planReminders(
        now: now,
        bills: [
          Bill(
            id: 'b',
            name: 'Netflix',
            amount: 649,
            kind: 'subscription',
            firstDue: DateTime(2026, 12, 15),
            autopay: true,
          ),
        ],
        cards: [
          (card, cardStatus(card, [spend(4000, DateTime(2026, 11, 20), card: 'k')], [], now)),
        ],
        expenses: [spend(20, now.subtract(const Duration(hours: 1)), note: 'Tea')],
        nothingDays: {},
        settings: const HabitSettings(),
      );
      final ids = plan.map((r) => r.id).toSet();
      expect(ids.contains(60), isFalse); // today's check-in skipped
      expect(ids.contains(61), isTrue);
      expect(plan.firstWhere((r) => r.id == 0).title, 'Netflix autopays tomorrow');
      expect(plan.firstWhere((r) => r.id == 42).title, 'HDFC card bill due today');
      expect(plan.firstWhere((r) => r.id == 42).at, DateTime(2026, 12, 25, 9));
      expect(plan.any((r) => r.id == 81), isTrue); // weekly
      expect(plan.firstWhere((r) => r.id == 81).at.weekday, DateTime.sunday);
    });
  });
}
