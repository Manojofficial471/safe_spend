import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local-only SQLite storage. Nothing ever leaves the device.
class AppDb {
  AppDb._();
  static final AppDb instance = AppDb._();

  Database? _db;
  Database get db => _db!;

  static const tables = [
    'expenses',
    'incomes',
    'goals',
    'wishlist',
    'occasions',
    'udhaar',
    'merchants',
    'settings',
    'cards',
    'card_payments',
  ];

  Future<void> open() async {
    final path = p.join(await getDatabasesPath(), 'safe_spend.db');
    _db = await openDatabase(
      path,
      version: 4,
      onUpgrade: (db, from, _) async {
        if (from < 2) await _createIncomes(db);
        if (from < 3) await _createBills(db);
        if (from < 4) await _migrate4(db);
      },
      onCreate: (db, _) async {
        await _createIncomes(db);
        await _createBills(db);
        await db.execute(
          '''CREATE TABLE expenses(
        id TEXT PRIMARY KEY, amount REAL, categoryId TEXT, note TEXT, merchant TEXT,
        upiId TEXT, date INTEGER, isWant INTEGER, payMode TEXT, occasionId TEXT, regret INTEGER)''',
        );
        await db.execute('CREATE INDEX idx_exp_date ON expenses(date)');
        await db.execute('''CREATE TABLE goals(
        id TEXT PRIMARY KEY, name TEXT, emoji TEXT, target REAL, saved REAL, color INTEGER)''');
        await db.execute('''CREATE TABLE wishlist(
        id TEXT PRIMARY KEY, name TEXT, price REAL, addedAt INTEGER, status TEXT)''');
        await db.execute('''CREATE TABLE occasions(
        id TEXT PRIMARY KEY, name TEXT, emoji TEXT, budget REAL)''');
        await db.execute(
          '''CREATE TABLE udhaar(
        id TEXT PRIMARY KEY, person TEXT, amount REAL, iOwe INTEGER, note TEXT, date INTEGER, settled INTEGER)''',
        );
        await db.execute('''CREATE TABLE merchants(
        upiId TEXT PRIMARY KEY, name TEXT, categoryId TEXT, lastAmount REAL)''');
        await db.execute('CREATE TABLE settings(key TEXT PRIMARY KEY, value TEXT)');
        await _migrate4(db);
      },
    );
  }

  static Future<void> _createIncomes(Database db) async {
    await db.execute('''CREATE TABLE incomes(
      id TEXT PRIMARY KEY, amount REAL, source TEXT, note TEXT, date INTEGER)''');
  }

  static Future<void> _createBills(Database db) async {
    await db.execute('''CREATE TABLE bills(
      id TEXT PRIMARY KEY, name TEXT, amount REAL, kind TEXT, firstDue INTEGER,
      intervalMonths INTEGER, isEmi INTEGER, totalCount INTEGER, paidCount INTEGER,
      remindDays INTEGER, payMode TEXT, baseIndex INTEGER)''');
  }

  /// v4: credit cards, card bill payments, card on expenses, autopay on bills.
  static Future<void> _migrate4(Database db) async {
    await db.execute('ALTER TABLE expenses ADD COLUMN cardId TEXT');
    await db.execute('ALTER TABLE bills ADD COLUMN autopay INTEGER');
    await db.execute('ALTER TABLE bills ADD COLUMN cardId TEXT');
    await db.execute('''CREATE TABLE cards(
      id TEXT PRIMARY KEY, bank TEXT, last4 TEXT, network TEXT, creditLimit REAL,
      statementDay INTEGER, dueDay INTEGER, interestRate REAL, remindDays INTEGER,
      autopay TEXT, addedAt INTEGER)''');
    await db.execute('''CREATE TABLE card_payments(
      id TEXT PRIMARY KEY, cardId TEXT, amount REAL, date INTEGER, auto INTEGER)''');
  }

  Future<List<Map<String, dynamic>>> all(String table, {String? orderBy}) =>
      db.query(table, orderBy: orderBy);

  Future<void> upsert(String table, Map<String, dynamic> row) =>
      db.insert(table, row, conflictAlgorithm: ConflictAlgorithm.replace);

  Future<void> delete(String table, String keyCol, String key) =>
      db.delete(table, where: '$keyCol = ?', whereArgs: [key]);

  Future<Map<String, String>> settings() async {
    final rows = await db.query('settings');
    return {for (final r in rows) r['key'] as String: r['value'] as String};
  }

  Future<void> setSetting(String key, String value) =>
      upsert('settings', {'key': key, 'value': value});

  /// Full backup as a JSON-friendly map.
  Future<Map<String, dynamic>> exportAll() async {
    final out = <String, dynamic>{'app': 'safe_spend', 'version': 1};
    for (final t in tables) {
      out[t] = await db.query(t);
    }
    return out;
  }

  Future<void> importAll(Map<String, dynamic> data) async {
    if (data['app'] != 'safe_spend') {
      throw const FormatException('Not a KaasuWise backup file');
    }
    await db.transaction((txn) async {
      for (final t in tables) {
        await txn.delete(t);
        for (final row in (data[t] as List? ?? const [])) {
          await txn.insert(t, Map<String, dynamic>.from(row as Map));
        }
      }
    });
  }
}
