import 'package:sqflite/sqflite.dart';

typedef Visit = Map<String, Object?>;

class Store {
  final Database db;
  Store(this.db);

  static Future<Store> open() async {
    final db = await openDatabase(
      'fieldlog.db',
      version: 1,
      onCreate: (db, _) async {
        await db.execute(
          'CREATE TABLE visits(id INTEGER PRIMARY KEY AUTOINCREMENT, shop TEXT, outcome TEXT, note TEXT, created INTEGER, synced INTEGER NOT NULL DEFAULT 0)',
        );
        await db.execute(
          'CREATE TABLE receipts(id INTEGER PRIMARY KEY, payload TEXT)',
        );
      },
    );
    return Store(db);
  }

  Future<void> save(String shop, String outcome, String note) async {
    await db.insert('visits', {
      'shop': shop,
      'outcome': outcome,
      'note': note,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<Visit>> today(DateTime now) {
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day + 1);
    return db.query(
      'visits',
      where: 'created >= ? AND created < ?',
      whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'created DESC, id DESC',
    );
  }

  Future<List<Visit>> pending() =>
      db.query('visits', where: 'synced = 0', orderBy: 'id');
  Future<void> acknowledge(int id) async {
    await db.update('visits', {'synced': 1}, where: 'id = ?', whereArgs: [id]);
  }
}
