import 'package:sqflite/sqflite.dart';

import '../utils/pin_hasher.dart';

/// Versi 1 — Schema awal MVP.
///
/// Mencakup semua tabel inti: stores, users, categories, products,
/// customers, transactions, transaction_items, payments, stock_movements,
/// settings.
Future<void> migrationV1(Database db) async {
  // ─── stores (singleton: hanya 1 row) ─────────────────────────
  await db.execute('''
    CREATE TABLE stores (
      id            TEXT PRIMARY KEY,
      name          TEXT NOT NULL,
      address       TEXT,
      phone         TEXT,
      logo_path     TEXT,
      tax_percent   REAL NOT NULL DEFAULT 0,
      business_mode TEXT NOT NULL DEFAULT 'retail',
      currency      TEXT NOT NULL DEFAULT 'IDR',
      created_at    TEXT NOT NULL,
      updated_at    TEXT NOT NULL
    )
  ''');

  // ─── users ───────────────────────────────────────────────────
  await db.execute('''
    CREATE TABLE users (
      id            TEXT PRIMARY KEY,
      name          TEXT NOT NULL,
      pin_hash      TEXT NOT NULL,
      salt          TEXT NOT NULL,
      role          TEXT NOT NULL DEFAULT 'cashier',
      is_active     INTEGER NOT NULL DEFAULT 1,
      created_at    TEXT NOT NULL,
      last_login_at TEXT
    )
  ''');

  // ─── categories ──────────────────────────────────────────────
  await db.execute('''
    CREATE TABLE categories (
      id          TEXT PRIMARY KEY,
      name        TEXT NOT NULL,
      color       INTEGER,
      icon        TEXT,
      sort_order  INTEGER NOT NULL DEFAULT 0,
      created_at  TEXT NOT NULL
    )
  ''');

  // ─── products ────────────────────────────────────────────────
  await db.execute('''
    CREATE TABLE products (
      id           TEXT PRIMARY KEY,
      name         TEXT NOT NULL,
      category_id  TEXT,
      barcode      TEXT,
      price        INTEGER NOT NULL DEFAULT 0,
      cost         INTEGER NOT NULL DEFAULT 0,
      stock        REAL NOT NULL DEFAULT 0,
      track_stock  INTEGER NOT NULL DEFAULT 1,
      min_stock    REAL NOT NULL DEFAULT 0,
      image_path   TEXT,
      is_active    INTEGER NOT NULL DEFAULT 1,
      created_at   TEXT NOT NULL,
      updated_at   TEXT NOT NULL,
      FOREIGN KEY (category_id) REFERENCES categories (id) ON DELETE SET NULL
    )
  ''');
  await db.execute('CREATE INDEX idx_products_category ON products(category_id)');
  await db.execute('CREATE INDEX idx_products_barcode ON products(barcode)');
  await db.execute('CREATE INDEX idx_products_name ON products(name)');

  // ─── customers ───────────────────────────────────────────────
  await db.execute('''
    CREATE TABLE customers (
      id          TEXT PRIMARY KEY,
      name        TEXT NOT NULL,
      phone       TEXT,
      points      INTEGER NOT NULL DEFAULT 0,
      created_at  TEXT NOT NULL
    )
  ''');

  // ─── transactions ────────────────────────────────────────────
  await db.execute('''
    CREATE TABLE transactions (
      id              TEXT PRIMARY KEY,
      code            TEXT NOT NULL UNIQUE,
      user_id         TEXT NOT NULL,
      customer_id     TEXT,
      table_no        TEXT,
      subtotal        INTEGER NOT NULL DEFAULT 0,
      discount_value  INTEGER NOT NULL DEFAULT 0,
      discount_type   TEXT NOT NULL DEFAULT 'amount',
      tax_value       INTEGER NOT NULL DEFAULT 0,
      total           INTEGER NOT NULL DEFAULT 0,
      paid            INTEGER NOT NULL DEFAULT 0,
      change_amount   INTEGER NOT NULL DEFAULT 0,
      status          TEXT NOT NULL DEFAULT 'open',
      note            TEXT,
      created_at      TEXT NOT NULL,
      paid_at         TEXT,
      voided_at       TEXT,
      voided_by       TEXT,
      FOREIGN KEY (user_id)     REFERENCES users (id),
      FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE SET NULL,
      FOREIGN KEY (voided_by)   REFERENCES users (id)
    )
  ''');
  await db.execute('CREATE INDEX idx_transactions_created ON transactions(created_at)');
  await db.execute('CREATE INDEX idx_transactions_status  ON transactions(status)');
  await db.execute('CREATE INDEX idx_transactions_user    ON transactions(user_id)');

  // ─── transaction_items ───────────────────────────────────────
  await db.execute('''
    CREATE TABLE transaction_items (
      id              TEXT PRIMARY KEY,
      transaction_id  TEXT NOT NULL,
      product_id      TEXT,
      product_name    TEXT NOT NULL,
      qty             REAL NOT NULL DEFAULT 1,
      price           INTEGER NOT NULL DEFAULT 0,
      cost            INTEGER NOT NULL DEFAULT 0,
      discount        INTEGER NOT NULL DEFAULT 0,
      note            TEXT,
      subtotal        INTEGER NOT NULL DEFAULT 0,
      FOREIGN KEY (transaction_id) REFERENCES transactions (id) ON DELETE CASCADE,
      FOREIGN KEY (product_id)     REFERENCES products (id)     ON DELETE SET NULL
    )
  ''');
  await db.execute('CREATE INDEX idx_tx_items_tx      ON transaction_items(transaction_id)');
  await db.execute('CREATE INDEX idx_tx_items_product ON transaction_items(product_id)');

  // ─── payments ────────────────────────────────────────────────
  await db.execute('''
    CREATE TABLE payments (
      id              TEXT PRIMARY KEY,
      transaction_id  TEXT NOT NULL,
      method          TEXT NOT NULL,
      amount          INTEGER NOT NULL DEFAULT 0,
      ref_no          TEXT,
      paid_at         TEXT NOT NULL,
      FOREIGN KEY (transaction_id) REFERENCES transactions (id) ON DELETE CASCADE
    )
  ''');
  await db.execute('CREATE INDEX idx_payments_tx ON payments(transaction_id)');

  // ─── stock_movements ─────────────────────────────────────────
  await db.execute('''
    CREATE TABLE stock_movements (
      id          TEXT PRIMARY KEY,
      product_id  TEXT NOT NULL,
      type        TEXT NOT NULL,
      qty         REAL NOT NULL DEFAULT 0,
      ref_type    TEXT,
      ref_id      TEXT,
      note        TEXT,
      created_at  TEXT NOT NULL,
      user_id     TEXT,
      FOREIGN KEY (product_id) REFERENCES products (id) ON DELETE CASCADE,
      FOREIGN KEY (user_id)    REFERENCES users (id)
    )
  ''');
  await db.execute('CREATE INDEX idx_stock_mov_product ON stock_movements(product_id)');
  await db.execute('CREATE INDEX idx_stock_mov_created ON stock_movements(created_at)');

  // ─── settings (key-value) ────────────────────────────────────
  await db.execute('''
    CREATE TABLE settings (
      key   TEXT PRIMARY KEY,
      value TEXT
    )
  ''');
}

/// Daftar migrasi terurut. Tambahkan migration baru di sini saat schema berubah.
final List<Future<void> Function(Database db)> migrations = [
  migrationV1, // index 0 → v1
  migrationV2, // index 1 → v2
];

/// Versi 2 — Hardening keamanan.
///
/// Menonaktifkan user lama yang masih memakai PIN default lemah (mis. seed
/// lama '123456') agar tidak bisa login. Pakai deactivate (bukan delete)
/// supaya tidak melanggar foreign key dari transaksi yang sudah ada.
Future<void> migrationV2(Database db) async {
  final rows = await db.query('users', columns: ['id', 'salt', 'pin_hash']);
  for (final r in rows) {
    final weak = ['123456', '000000', '111111', '1234', '0000'].any(
      (p) => PinHasher.verify(
        pin: p,
        salt: r['salt'] as String,
        expectedHash: r['pin_hash'] as String,
      ),
    );
    if (weak) {
      await db.update('users', {'is_active': 0},
          where: 'id = ?', whereArgs: [r['id']]);
    }
  }
}
