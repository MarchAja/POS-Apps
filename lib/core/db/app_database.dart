import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';
import 'migrations.dart';
import 'seed_data.dart';

/// Pengelola koneksi database SQLite (singleton).
///
/// Pemakaian:
/// ```
/// await AppDatabase.instance.init();
/// final db = AppDatabase.instance.db;
/// ```
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  /// Database aktif. Pastikan `init()` sudah dipanggil sebelumnya.
  Database get db {
    final d = _db;
    if (d == null) {
      throw StateError(
        'AppDatabase belum di-init. Panggil AppDatabase.instance.init() di main().',
      );
    }
    return d;
  }

  /// Buka / buat database. Idempotent.
  Future<void> init() async {
    if (_db != null) return;

    final docsDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(docsDir.path, AppConstants.dbFileName);

    _db = await openDatabase(
      dbPath,
      version: AppConstants.dbVersion,
      onConfigure: _onConfigure,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  Future<void> _onConfigure(Database db) async {
    // Aktifkan foreign key constraint (default off di SQLite).
    await db.execute('PRAGMA foreign_keys = ON');
  }

  Future<void> _onCreate(Database db, int version) async {
    // Jalankan semua migrasi dari awal.
    for (var i = 0; i < version; i++) {
      await migrations[i](db);
    }
    // Seed data hanya saat fresh install.
    await SeedData.populate(db);
  }

  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    for (var i = oldVersion; i < newVersion; i++) {
      await migrations[i](db);
    }
  }

  /// Tutup database (umumnya tidak dipanggil — biarkan OS handle).
  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  /// Hapus seluruh database (factory reset). HARUS konfirmasi user dulu.
  Future<void> deleteEverything() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(docsDir.path, AppConstants.dbFileName);
    await close();
    await deleteDatabase(dbPath);
  }
}
