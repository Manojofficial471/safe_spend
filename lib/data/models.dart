import 'package:flutter/material.dart';

class Category {
  final String id;
  final String name;
  final IconData icon;
  final Color color;
  final bool defaultWant;
  const Category(this.id, this.name, this.icon, this.color, this.defaultWant);
}

const categories = <Category>[
  Category('food', 'Food', Icons.restaurant_rounded, Color(0xFFFFFFFF), true),
  Category('grocery', 'Groceries', Icons.shopping_cart_rounded, Color(0xFFE6E6E6), false),
  Category('travel', 'Travel', Icons.local_taxi_rounded, Color(0xFFCCCCCC), false),
  Category('shopping', 'Shopping', Icons.shopping_bag_rounded, Color(0xFFB3B3B3), true),
  Category('bills', 'Bills', Icons.receipt_long_rounded, Color(0xFF999999), false),
  Category('fun', 'Fun', Icons.movie_rounded, Color(0xFFF2F2F2), true),
  Category('health', 'Health', Icons.medical_services_rounded, Color(0xFFD9D9D9), false),
  Category('fuel', 'Fuel', Icons.local_gas_station_rounded, Color(0xFFBFBFBF), false),
  Category('gifts', 'Gifts', Icons.card_giftcard_rounded, Color(0xFFA6A6A6), true),
  Category('other', 'Other', Icons.category_rounded, Color(0xFF8C8C8C), false),
];

Category categoryById(String id) =>
    categories.firstWhere((c) => c.id == id, orElse: () => categories.last);

class Expense {
  final String id;
  final double amount;
  final String categoryId;
  final String note;
  final String? merchant;
  final String? upiId;
  final DateTime date;
  final bool isWant;
  final String payMode; // upi | cash | card
  final String? occasionId;
  final int? regret; // null = not asked, 1 = worth it, 0 = regret
  final String? cardId; // credit card used, if any

  Expense({
    required this.id,
    required this.amount,
    required this.categoryId,
    this.note = '',
    this.merchant,
    this.upiId,
    required this.date,
    this.isWant = false,
    this.payMode = 'upi',
    this.occasionId,
    this.regret,
    this.cardId,
  });

  Category get category => categoryById(categoryId);
  String get title =>
      (merchant?.isNotEmpty ?? false) ? merchant! : (note.isNotEmpty ? note : category.name);

  Map<String, dynamic> toMap() => {
    'id': id,
    'amount': amount,
    'categoryId': categoryId,
    'note': note,
    'merchant': merchant,
    'upiId': upiId,
    'date': date.millisecondsSinceEpoch,
    'isWant': isWant ? 1 : 0,
    'payMode': payMode,
    'occasionId': occasionId,
    'regret': regret,
    'cardId': cardId,
  };

  factory Expense.fromMap(Map<String, dynamic> m) => Expense(
    id: m['id'] as String,
    amount: (m['amount'] as num).toDouble(),
    categoryId: m['categoryId'] as String,
    note: (m['note'] as String?) ?? '',
    merchant: m['merchant'] as String?,
    upiId: m['upiId'] as String?,
    date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
    isWant: (m['isWant'] as int? ?? 0) == 1,
    payMode: (m['payMode'] as String?) ?? 'upi',
    occasionId: m['occasionId'] as String?,
    regret: m['regret'] as int?,
    cardId: m['cardId'] as String?,
  );

  Expense copyWith({int? regret}) => Expense(
    id: id,
    amount: amount,
    categoryId: categoryId,
    note: note,
    merchant: merchant,
    upiId: upiId,
    date: date,
    isWant: isWant,
    payMode: payMode,
    occasionId: occasionId,
    regret: regret ?? this.regret,
    cardId: cardId,
  );
}

const incomeSources = <(String, String, IconData)>[
  ('salary', 'Salary', Icons.work_rounded),
  ('freelance', 'Freelance', Icons.laptop_mac_rounded),
  ('business', 'Business', Icons.storefront_rounded),
  ('gift', 'Gift', Icons.card_giftcard_rounded),
  ('refund', 'Refund', Icons.replay_rounded),
  ('other', 'Other', Icons.add_card_rounded),
];

(String, String, IconData) incomeSourceById(String id) =>
    incomeSources.firstWhere((s) => s.$1 == id, orElse: () => incomeSources.last);

class Income {
  final String id;
  final double amount;
  final String source;
  final String note;
  final DateTime date;

  Income({
    required this.id,
    required this.amount,
    required this.source,
    this.note = '',
    required this.date,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'amount': amount,
    'source': source,
    'note': note,
    'date': date.millisecondsSinceEpoch,
  };

  factory Income.fromMap(Map<String, dynamic> m) => Income(
    id: m['id'] as String,
    amount: (m['amount'] as num).toDouble(),
    source: (m['source'] as String?) ?? 'other',
    note: (m['note'] as String?) ?? '',
    date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
  );
}

class Goal {
  final String id;
  final String name;
  final String emoji;
  final double target;
  final double saved;
  final int color;

  Goal({
    required this.id,
    required this.name,
    required this.emoji,
    required this.target,
    this.saved = 0,
    required this.color,
  });

  double get progress => target <= 0 ? 0 : (saved / target).clamp(0, 1).toDouble();

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'emoji': emoji,
    'target': target,
    'saved': saved,
    'color': color,
  };

  factory Goal.fromMap(Map<String, dynamic> m) => Goal(
    id: m['id'] as String,
    name: m['name'] as String,
    emoji: m['emoji'] as String,
    target: (m['target'] as num).toDouble(),
    saved: (m['saved'] as num).toDouble(),
    color: m['color'] as int,
  );

  Goal copyWith({double? saved}) => Goal(
    id: id,
    name: name,
    emoji: emoji,
    target: target,
    saved: saved ?? this.saved,
    color: color,
  );
}

class WishItem {
  final String id;
  final String name;
  final double price;
  final DateTime addedAt;
  final String status; // waiting | bought | skipped

  WishItem({
    required this.id,
    required this.name,
    required this.price,
    required this.addedAt,
    this.status = 'waiting',
  });

  static const coolOff = Duration(hours: 48);
  Duration get remaining {
    final r = addedAt.add(coolOff).difference(DateTime.now());
    return r.isNegative ? Duration.zero : r;
  }

  bool get ready => status == 'waiting' && remaining == Duration.zero;

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'price': price,
    'addedAt': addedAt.millisecondsSinceEpoch,
    'status': status,
  };

  factory WishItem.fromMap(Map<String, dynamic> m) => WishItem(
    id: m['id'] as String,
    name: m['name'] as String,
    price: (m['price'] as num).toDouble(),
    addedAt: DateTime.fromMillisecondsSinceEpoch(m['addedAt'] as int),
    status: m['status'] as String,
  );

  WishItem copyWith({String? status}) =>
      WishItem(id: id, name: name, price: price, addedAt: addedAt, status: status ?? this.status);
}

class Occasion {
  final String id;
  final String name;
  final String emoji;
  final double budget;

  Occasion({required this.id, required this.name, required this.emoji, required this.budget});

  Map<String, dynamic> toMap() => {'id': id, 'name': name, 'emoji': emoji, 'budget': budget};

  factory Occasion.fromMap(Map<String, dynamic> m) => Occasion(
    id: m['id'] as String,
    name: m['name'] as String,
    emoji: m['emoji'] as String,
    budget: (m['budget'] as num).toDouble(),
  );
}

class Udhaar {
  final String id;
  final String person;
  final double amount;
  final bool iOwe; // true = I owe them, false = they owe me
  final String note;
  final DateTime date;
  final bool settled;

  Udhaar({
    required this.id,
    required this.person,
    required this.amount,
    required this.iOwe,
    this.note = '',
    required this.date,
    this.settled = false,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'person': person,
    'amount': amount,
    'iOwe': iOwe ? 1 : 0,
    'note': note,
    'date': date.millisecondsSinceEpoch,
    'settled': settled ? 1 : 0,
  };

  factory Udhaar.fromMap(Map<String, dynamic> m) => Udhaar(
    id: m['id'] as String,
    person: m['person'] as String,
    amount: (m['amount'] as num).toDouble(),
    iOwe: (m['iOwe'] as int) == 1,
    note: (m['note'] as String?) ?? '',
    date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
    settled: (m['settled'] as int) == 1,
  );

  Udhaar copyWith({bool? settled}) => Udhaar(
    id: id,
    person: person,
    amount: amount,
    iOwe: iOwe,
    note: note,
    date: date,
    settled: settled ?? this.settled,
  );
}

class Merchant {
  final String upiId;
  final String name;
  final String categoryId;
  final double lastAmount;

  Merchant({
    required this.upiId,
    required this.name,
    required this.categoryId,
    required this.lastAmount,
  });

  Map<String, dynamic> toMap() => {
    'upiId': upiId,
    'name': name,
    'categoryId': categoryId,
    'lastAmount': lastAmount,
  };

  factory Merchant.fromMap(Map<String, dynamic> m) => Merchant(
    upiId: m['upiId'] as String,
    name: m['name'] as String,
    categoryId: m['categoryId'] as String,
    lastAmount: (m['lastAmount'] as num).toDouble(),
  );
}

// ───────────────────────── Bills & EMIs ─────────────────────────

/// Bill kinds → (label, icon).
const billKinds = <String, (String, IconData)>{
  'rent': ('Rent', Icons.home_outlined),
  'electricity': ('Electricity', Icons.bolt_rounded),
  'water': ('Water', Icons.water_drop_outlined),
  'gas': ('Gas', Icons.local_fire_department_outlined),
  'phone': ('Mobile', Icons.smartphone_rounded),
  'internet': ('Internet', Icons.wifi_rounded),
  'subscription': ('Subscription', Icons.subscriptions_outlined),
  'insurance': ('Insurance', Icons.health_and_safety_outlined),
  'loan': ('Loan EMI', Icons.account_balance_outlined),
  'card': ('Credit card', Icons.credit_card_rounded),
  'school': ('Fees', Icons.school_outlined),
  'other': ('Other', Icons.receipt_long_outlined),
};

/// A repeating bill or a fixed-length EMI.
///
/// Due dates are derived: [firstDue] is the due date of occurrence
/// [baseIndex]; occurrence n is that date + (n − baseIndex) × [intervalMonths]
/// (day clamped to the month's length). [paidCount] occurrences are settled,
/// so the next one due is occurrence [paidCount].
class Bill {
  final String id;
  final String name;
  final double amount;
  final String kind;
  final DateTime firstDue;
  final int intervalMonths; // 1 monthly, 3 quarterly, 12 yearly
  final bool isEmi;
  final int totalCount; // EMIs: number of instalments; bills: 0 = forever
  final int paidCount;
  final int remindDays; // remind this many days before (0 = on the day)
  final String payMode;
  final int baseIndex;

  /// Auto-debited (subscriptions, mandates): logged automatically on the due date.
  final bool autopay;
  final String? cardId; // charged to this credit card

  Bill({
    required this.id,
    required this.name,
    required this.amount,
    required this.kind,
    required this.firstDue,
    this.intervalMonths = 1,
    this.isEmi = false,
    this.totalCount = 0,
    this.paidCount = 0,
    this.remindDays = 1,
    this.payMode = 'upi',
    this.baseIndex = 0,
    this.autopay = false,
    this.cardId,
  });

  IconData get icon => (billKinds[kind] ?? billKinds['other']!).$2;
  bool get finished => totalCount > 0 && paidCount >= totalCount;
  int get remainingCount => totalCount > 0 ? totalCount - paidCount : 0;
  double get remainingAmount => remainingCount * amount;

  DateTime dueAt(int n) {
    final m = firstDue.month - 1 + (n - baseIndex) * intervalMonths;
    final y = firstDue.year + (m / 12).floor(), month = m % 12 + 1;
    final last = DateTime(y, month + 1, 0).day;
    return DateTime(y, month, firstDue.day > last ? last : firstDue.day);
  }

  DateTime get nextDue => dueAt(paidCount);

  /// Whole days from [today] until the next due date (negative = overdue).
  int daysUntil(DateTime today) =>
      nextDue.difference(DateTime(today.year, today.month, today.day)).inDays;

  String get repeatLabel => switch (intervalMonths) {
    1 => 'Monthly',
    3 => 'Quarterly',
    6 => 'Half-yearly',
    12 => 'Yearly',
    _ => 'Every $intervalMonths months',
  };

  Map<String, dynamic> toMap() => {
    'id': id,
    'name': name,
    'amount': amount,
    'kind': kind,
    'firstDue': firstDue.millisecondsSinceEpoch,
    'intervalMonths': intervalMonths,
    'isEmi': isEmi ? 1 : 0,
    'totalCount': totalCount,
    'paidCount': paidCount,
    'remindDays': remindDays,
    'payMode': payMode,
    'baseIndex': baseIndex,
    'autopay': autopay ? 1 : 0,
    'cardId': cardId,
  };

  factory Bill.fromMap(Map<String, dynamic> m) => Bill(
    id: m['id'] as String,
    name: m['name'] as String,
    amount: (m['amount'] as num).toDouble(),
    kind: (m['kind'] as String?) ?? 'other',
    firstDue: DateTime.fromMillisecondsSinceEpoch(m['firstDue'] as int),
    intervalMonths: (m['intervalMonths'] as int?) ?? 1,
    isEmi: (m['isEmi'] as int? ?? 0) == 1,
    totalCount: (m['totalCount'] as int?) ?? 0,
    paidCount: (m['paidCount'] as int?) ?? 0,
    remindDays: (m['remindDays'] as int?) ?? 1,
    payMode: (m['payMode'] as String?) ?? 'upi',
    baseIndex: (m['baseIndex'] as int?) ?? 0,
    autopay: (m['autopay'] as int? ?? 0) == 1,
    cardId: m['cardId'] as String?,
  );

  Bill copyWith({
    String? name,
    double? amount,
    String? kind,
    DateTime? firstDue,
    int? intervalMonths,
    bool? isEmi,
    int? totalCount,
    int? paidCount,
    int? remindDays,
    String? payMode,
    bool? autopay,
    String? Function()? cardId,
  }) => Bill(
    id: id,
    name: name ?? this.name,
    amount: amount ?? this.amount,
    kind: kind ?? this.kind,
    firstDue: firstDue ?? this.firstDue,
    intervalMonths: intervalMonths ?? this.intervalMonths,
    isEmi: isEmi ?? this.isEmi,
    totalCount: totalCount ?? this.totalCount,
    paidCount: paidCount ?? this.paidCount,
    remindDays: remindDays ?? this.remindDays,
    payMode: payMode ?? this.payMode,
    baseIndex: baseIndex,
    autopay: autopay ?? this.autopay,
    cardId: cardId != null ? cardId() : this.cardId,
  );
}

// ───────────────────────── Credit cards ─────────────────────────

/// A credit card. Spends on it are normal expenses with [Expense.cardId];
/// bill payments are [CardPayment]s (not expenses, so nothing counts twice).
class CreditCard {
  final String id;
  final String bank; // e.g. "HDFC Millennia"
  final String last4;
  final String network; // visa | mastercard | rupay | amex | other
  final double limit;
  final int statementDay; // bill generation day (1–31)
  final int dueDay; // payment due day (1–31)
  final double interestRate; // % per month on unpaid balance
  final int remindDays;
  final String autopay; // off | min | full
  final DateTime addedAt;

  CreditCard({
    required this.id,
    required this.bank,
    required this.last4,
    required this.network,
    required this.limit,
    required this.statementDay,
    required this.dueDay,
    this.interestRate = 3.5,
    this.remindDays = 3,
    this.autopay = 'off',
    required this.addedAt,
  });

  /// The billing cycle starts the day after the bill is generated.
  int get cycleStartDay => statementDay % 31 + 1;

  static DateTime _on(int y, int m, int day) {
    final last = DateTime(y, m + 1, 0).day;
    return DateTime(y, m, day > last ? last : day);
  }

  /// Most recent bill date on or before [today].
  DateTime lastStatement(DateTime today) {
    final t = DateTime(today.year, today.month, today.day);
    final s = _on(t.year, t.month, statementDay);
    return s.isAfter(t) ? _on(t.year, t.month - 1, statementDay) : s;
  }

  DateTime nextStatement(DateTime today) {
    final s = lastStatement(today);
    return _on(s.year, s.month + 1, statementDay);
  }

  /// Payment due date for the bill generated on [statement].
  DateTime dueAfter(DateTime statement) {
    final d = _on(statement.year, statement.month, dueDay);
    return d.isAfter(statement) ? d : _on(statement.year, statement.month + 1, dueDay);
  }

  String get autopayLabel => switch (autopay) {
    'min' => 'Minimum due',
    'full' => 'Full amount',
    _ => 'Off',
  };

  String get label => last4.isEmpty ? bank : '$bank ·· $last4';

  Map<String, dynamic> toMap() => {
    'id': id,
    'bank': bank,
    'last4': last4,
    'network': network,
    'creditLimit': limit,
    'statementDay': statementDay,
    'dueDay': dueDay,
    'interestRate': interestRate,
    'remindDays': remindDays,
    'autopay': autopay,
    'addedAt': addedAt.millisecondsSinceEpoch,
  };

  factory CreditCard.fromMap(Map<String, dynamic> m) => CreditCard(
    id: m['id'] as String,
    bank: (m['bank'] as String?) ?? '',
    last4: (m['last4'] as String?) ?? '',
    network: (m['network'] as String?) ?? 'other',
    limit: (m['creditLimit'] as num?)?.toDouble() ?? 0,
    statementDay: (m['statementDay'] as int?) ?? 1,
    dueDay: (m['dueDay'] as int?) ?? 20,
    interestRate: (m['interestRate'] as num?)?.toDouble() ?? 3.5,
    remindDays: (m['remindDays'] as int?) ?? 3,
    autopay: (m['autopay'] as String?) ?? 'off',
    addedAt: DateTime.fromMillisecondsSinceEpoch(m['addedAt'] as int),
  );
}

class CardPayment {
  final String id;
  final String cardId;
  final double amount;
  final DateTime date;
  final bool auto;
  CardPayment({
    required this.id,
    required this.cardId,
    required this.amount,
    required this.date,
    this.auto = false,
  });

  Map<String, dynamic> toMap() => {
    'id': id,
    'cardId': cardId,
    'amount': amount,
    'date': date.millisecondsSinceEpoch,
    'auto': auto ? 1 : 0,
  };

  factory CardPayment.fromMap(Map<String, dynamic> m) => CardPayment(
    id: m['id'] as String,
    cardId: m['cardId'] as String,
    amount: (m['amount'] as num).toDouble(),
    date: DateTime.fromMillisecondsSinceEpoch(m['date'] as int),
    auto: (m['auto'] as int? ?? 0) == 1,
  );
}

/// Where a card stands today.
class CardStatus {
  final DateTime lastStatement, nextStatement, dueDate, cycleStart;
  final double billed; // last bill still owed
  final double unbilled; // spends since the last bill
  final double outstanding; // everything owed
  final double available; // limit − outstanding
  final double minDue;
  final double interestIfCarried; // ≈ a month's interest if the bill isn't paid in full
  final bool overdue;

  const CardStatus({
    required this.lastStatement,
    required this.nextStatement,
    required this.dueDate,
    required this.cycleStart,
    required this.billed,
    required this.unbilled,
    required this.outstanding,
    required this.available,
    required this.minDue,
    required this.interestIfCarried,
    required this.overdue,
  });

  bool get paid => billed <= 0.5;
}

/// Pure calculation of a card's status from its spends and payments.
/// Payments clear the oldest (billed) amount first.
CardStatus cardStatus(
  CreditCard card,
  Iterable<Expense> spends,
  Iterable<CardPayment> payments,
  DateTime now,
) {
  final last = card.lastStatement(now);
  final cycleEnd = DateTime(last.year, last.month, last.day + 1); // end of bill day
  double billedSpends = 0, unbilled = 0, paid = 0;
  for (final e in spends) {
    if (e.cardId != card.id) continue;
    e.date.isBefore(cycleEnd) ? billedSpends += e.amount : unbilled += e.amount;
  }
  for (final p in payments) {
    if (p.cardId == card.id) paid += p.amount;
  }
  final billed = (billedSpends - paid).clamp(0.0, double.infinity);
  final extraPaid = (paid - billedSpends).clamp(0.0, double.infinity);
  final unbilledLeft = (unbilled - extraPaid).clamp(0.0, double.infinity);
  final outstanding = billed + unbilledLeft;
  final due = card.dueAfter(last);
  final today = DateTime(now.year, now.month, now.day);
  final minDue = billed <= 0
      ? 0.0
      : (billed * 0.05 < 200 ? (billed < 200 ? billed : 200.0) : billed * 0.05);
  return CardStatus(
    lastStatement: last,
    nextStatement: card.nextStatement(now),
    dueDate: due,
    cycleStart: cycleEnd,
    billed: billed,
    unbilled: unbilledLeft,
    outstanding: outstanding,
    available: card.limit - outstanding,
    minDue: minDue,
    interestIfCarried: billed * card.interestRate / 100,
    overdue: billed > 0.5 && today.isAfter(due),
  );
}
