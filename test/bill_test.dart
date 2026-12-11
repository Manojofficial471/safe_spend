import 'package:flutter_test/flutter_test.dart';
import 'package:safe_spend/data/models.dart';

Bill _bill(DateTime due, {int base = 0, int paid = 0, int interval = 1, int total = 0}) => Bill(
  id: 'b',
  name: 'Rent',
  amount: 1000,
  kind: 'rent',
  firstDue: due,
  baseIndex: base,
  paidCount: paid,
  intervalMonths: interval,
  isEmi: total > 0,
  totalCount: total,
);

void main() {
  test('monthly bill on the 31st clamps to short months and comes back', () {
    final b = _bill(DateTime(2026, 1, 31));
    expect(b.dueAt(1), DateTime(2026, 2, 28));
    expect(b.dueAt(2), DateTime(2026, 3, 31));
    expect(b.dueAt(3), DateTime(2026, 4, 30));
  });

  test('paying moves the next due date forward and wraps the year', () {
    final b = _bill(DateTime(2026, 11, 5), paid: 2);
    expect(b.nextDue, DateTime(2027, 1, 5));
  });

  test('EMI created part-way: picked date is the next one due', () {
    final b = _bill(DateTime(2026, 12, 15), base: 4, paid: 4, total: 12);
    expect(b.nextDue, DateTime(2026, 12, 15));
    expect(b.dueAt(0), DateTime(2026, 8, 15)); // earlier instalments go back in time
    expect(b.remainingCount, 8);
    expect(b.remainingAmount, 8000);
    expect(b.copyWith(paidCount: 12).finished, isTrue);
  });

  test('yearly bill and days-until', () {
    final b = _bill(DateTime(2026, 12, 20), interval: 12);
    expect(b.dueAt(1), DateTime(2027, 12, 20));
    expect(b.daysUntil(DateTime(2026, 12, 11, 18, 30)), 9);
    expect(b.daysUntil(DateTime(2026, 12, 22)), -2);
  });
}
