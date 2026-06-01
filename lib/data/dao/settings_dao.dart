import 'package:sqflite/sqflite.dart';

/// DAO untuk tabel `settings` (key-value store).
class SettingsDao {
  final Database db;
  SettingsDao(this.db);

  Future<String?> get(String key) async {
    final rows = await db.query(
      'settings',
      where: 'key = ?',
      whereArgs: [key],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    return rows.first['value'] as String?;
  }

  Future<Map<String, String?>> getAll() async {
    final rows = await db.query('settings');
    return {
      for (final r in rows) r['key'] as String: r['value'] as String?,
    };
  }

  Future<void> set(String key, String? value) async {
    await db.insert(
      'settings',
      {'key': key, 'value': value},
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> setAll(Map<String, String?> entries) async {
    await db.transaction((txn) async {
      for (final e in entries.entries) {
        await txn.insert(
          'settings',
          {'key': e.key, 'value': e.value},
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      }
    });
  }

  Future<void> delete(String key) async {
    await db.delete('settings', where: 'key = ?', whereArgs: [key]);
  }
}
