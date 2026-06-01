# Kasir Kiro — Technical Design

> Dokumen arsitektur, skema data, dan keputusan teknis untuk implementasi.

---

## 1. Tech Stack

| Layer | Pilihan | Alasan |
|-------|---------|--------|
| **Framework** | Flutter 3.44 (Dart 3.12) | UI smooth, offline-first ready, maintain 1 codebase Android (siap iOS jika diperluas) |
| **State management** | Riverpod 2.x | Type-safe, testable, scoped, no BuildContext lookup |
| **Database** | SQLite via `sqflite` | Relational cocok untuk transaksi, support `BEGIN/COMMIT`, mature |
| **Routing** | `go_router` | Declarative, deep-link ready, type-safe |
| **DI** | Riverpod (providers) | Tidak butuh package DI tambahan |
| **Form & Validation** | `reactive_forms` atau bawaan | Built-in, mengurangi boilerplate |
| **Tanggal/Format** | `intl` | Locale id_ID, format Rupiah |
| **Charts** | `fl_chart` | Ringan, kustomisasi tinggi |
| **Barcode scan** | `mobile_scanner` | Ringan, modern (tidak deprecated seperti barcode_scan2) |
| **Bluetooth printer** | `esc_pos_utils` + `print_bluetooth_thermal` | Generate ESC/POS bytes + Bluetooth print |
| **PDF** | `pdf` + `printing` | Generate & share struk/laporan PDF |
| **File picker** | `file_picker` | Backup/restore + import CSV |
| **Permissions** | `permission_handler` | Request runtime permissions Bluetooth & camera |
| **Logging** | `logger` | Pretty log dev mode |

## 2. Arsitektur — Layered + Feature-First

```
Presentation (Widgets, Pages, Riverpod Notifiers)
        │
        ▼
Domain (Models, Use cases — opsional, untuk MVP digabung di Repo)
        │
        ▼
Data (Repositories, DAO, Local DB)
        │
        ▼
Infrastructure (SQLite, Bluetooth, FileSystem)
```

**Pattern:** Feature-first folder. Setiap fitur (pos, products, reports, dst) memiliki sub-folder berisi `pages/`, `widgets/`, `providers/`, `models/` (jika spesifik).

**Komunikasi:** UI ↔ Provider ↔ Repository ↔ DAO ↔ DB.

## 3. Struktur Folder

```
kasir_kiro/
├── android/
├── docs/
│   ├── requirements.md
│   └── design.md
├── lib/
│   ├── main.dart                    # entry point, init Flutter binding & DB
│   ├── app.dart                     # MaterialApp.router, theme, locale
│   │
│   ├── core/
│   │   ├── constants/               # AppConstants, Routes, AssetPaths
│   │   ├── theme/                   # AppTheme (light/dark), TextStyles, AppColors
│   │   ├── db/
│   │   │   ├── app_database.dart    # SQLite open/upgrade
│   │   │   ├── migrations.dart      # versioned schema migrations
│   │   │   └── seed_data.dart       # default categories, settings
│   │   ├── router/
│   │   │   └── app_router.dart      # go_router config
│   │   ├── utils/
│   │   │   ├── formatters.dart      # currency, date
│   │   │   ├── validators.dart
│   │   │   ├── id_generator.dart    # transaction code (TRX-YYYYMMDD-NNNN)
│   │   │   └── pin_hasher.dart      # SHA-256 + salt
│   │   ├── printer/
│   │   │   ├── escpos_builder.dart  # build receipt bytes
│   │   │   └── printer_service.dart # Bluetooth pair/print
│   │   └── error/
│   │       ├── failures.dart
│   │       └── result.dart          # Result<T> = Ok(T) | Err(Failure)
│   │
│   ├── data/
│   │   ├── models/                  # Plain Dart classes
│   │   │   ├── store.dart
│   │   │   ├── user.dart
│   │   │   ├── category.dart
│   │   │   ├── product.dart
│   │   │   ├── customer.dart
│   │   │   ├── transaction.dart
│   │   │   ├── transaction_item.dart
│   │   │   ├── payment.dart
│   │   │   ├── stock_movement.dart
│   │   │   └── setting.dart
│   │   ├── dao/                     # SQL CRUD per table
│   │   │   ├── product_dao.dart
│   │   │   ├── transaction_dao.dart
│   │   │   └── ...
│   │   └── repositories/            # business logic / aggregation
│   │       ├── auth_repository.dart
│   │       ├── product_repository.dart
│   │       ├── transaction_repository.dart
│   │       ├── stock_repository.dart
│   │       ├── report_repository.dart
│   │       └── settings_repository.dart
│   │
│   ├── features/
│   │   ├── auth/
│   │   │   ├── pages/login_page.dart
│   │   │   ├── pages/onboarding_page.dart
│   │   │   ├── widgets/pin_pad.dart
│   │   │   └── providers/auth_provider.dart
│   │   ├── pos/
│   │   │   ├── pages/pos_page.dart
│   │   │   ├── pages/payment_page.dart
│   │   │   ├── pages/receipt_page.dart
│   │   │   ├── widgets/cart_panel.dart
│   │   │   ├── widgets/product_grid.dart
│   │   │   └── providers/cart_provider.dart
│   │   ├── products/
│   │   ├── categories/
│   │   ├── customers/
│   │   ├── transactions/            # history
│   │   ├── reports/
│   │   ├── stock/
│   │   └── settings/
│   │
│   └── shared/
│       └── widgets/                 # AppButton, EmptyState, ErrorView, dll
├── assets/
│   ├── icons/
│   └── images/
├── test/
└── pubspec.yaml
```

## 4. Skema Database (SQLite)

### 4.1 Tabel & Relasi

```
stores (singleton, 1 row)
  id, name, address, phone, logo_path, tax_percent, business_mode, currency, created_at, updated_at

users
  id, name, pin_hash, salt, role, is_active, created_at, last_login_at

categories
  id, name, color, icon, sort_order, created_at

products
  id, name, category_id (FK), barcode, price, cost, stock, track_stock,
  min_stock, image_path, is_active, created_at, updated_at
  INDEX(barcode), INDEX(category_id), INDEX(name)

customers
  id, name, phone, points, created_at

transactions
  id, code (unique, e.g. TRX-20260527-0001), user_id (FK), customer_id (FK, nullable),
  table_no (nullable), subtotal, discount_value, discount_type (amount|percent),
  tax_value, total, paid, change, status (open|paid|void), note,
  created_at, paid_at, voided_at, voided_by (FK user)
  INDEX(created_at), INDEX(status), INDEX(user_id)

transaction_items
  id, transaction_id (FK), product_id (FK), product_name (snapshot),
  qty, price (snapshot), cost (snapshot), discount, note, subtotal
  INDEX(transaction_id), INDEX(product_id)

payments
  id, transaction_id (FK), method (cash|qris|transfer|card), amount, ref_no, paid_at
  INDEX(transaction_id)

stock_movements
  id, product_id (FK), type (in|out|adjust), qty, ref_type (transaction|opname|manual),
  ref_id, note, created_at, user_id
  INDEX(product_id), INDEX(created_at)

settings
  key (PK), value
```

**Kunci desain:**
- **Snapshot price/name** di `transaction_items` agar laporan historis tidak berubah saat produk diedit.
- **Soft delete** untuk produk via `is_active`, bukan hard delete (jaga riwayat).
- **Pajak & diskon disimpan sebagai value & type** untuk audit trail.
- **`code` transaksi** human-readable & unik per hari untuk tracking manual.

### 4.2 Migrations

- `migrations.dart` menyimpan list `Migration(version, up)`.
- App startup: cek `PRAGMA user_version`, jalankan migration berurutan sampai versi terbaru.
- Versi awal MVP = `1`.

### 4.3 Seed Data Default

- 1 store kosong (placeholder, diisi di onboarding).
- 1 admin user default (`PIN: 123456`, harus diganti di first-login).
- Kategori sample: "Makanan", "Minuman", "Lainnya".
- Settings default: `tax_percent=0`, `business_mode=retail`, `currency=IDR`, `locale=id_ID`.

## 5. Alur Kunci

### 5.1 Alur Transaksi (POS)
```
[POS Page]
  └─> Tambah item (search/scan) → CartProvider.addItem()
      └─> Cek stok > 0 (kalau track_stock)
  └─> Edit qty / diskon item
  └─> Tap "Bayar"
      └─> [Payment Page]
          └─> Pilih metode → input nominal
          └─> Kalkulasi kembalian
          └─> Tap "Selesaikan"
              └─> DB BEGIN
                ├─ Insert transaction (status=paid)
                ├─ Insert transaction_items
                ├─ Insert payments
                ├─ Update products.stock (track_stock=true)
                └─ Insert stock_movements (type=out)
              └─ DB COMMIT
              └─> Print struk (Bluetooth) + show ReceiptPage
```

### 5.2 Alur Login
```
App start → AppDatabase.open() → check stores.exists()
  ├─ NO  → OnboardingPage (setup store + admin)
  └─ YES → LoginPage (PIN pad)
            └─ verifyPin() → match? → set currentUser → MainShell
                                    └─ no match → error
```

### 5.3 Alur Cetak Struk
```
buildReceipt(transaction) → bytes (ESC/POS)
  → BluetoothPrinter.connect(default device)
  → BluetoothPrinter.write(bytes)
  → fallback: jika gagal connect → tampilkan dialog "Pilih printer / Skip"
```

## 6. Strategi Performa

| Area | Strategi |
|------|----------|
| Listing produk/transaksi | `ListView.builder` + pagination LIMIT 50 |
| Search produk | Debounce 300 ms + `LIKE %q%` dengan index `name` |
| Laporan | Aggregation di SQL (`SUM`, `GROUP BY`), bukan di Dart |
| Image produk | Resize ke 256x256 saat simpan, simpan path bukan blob |
| Rebuild | Riverpod `select` + `const` widgets |
| Startup | DB init di `main()` async sebelum `runApp` |

## 7. Permissions & Manifest (Android)

```xml
<!-- Bluetooth printer -->
<uses-permission android:name="android.permission.BLUETOOTH" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.BLUETOOTH_ADMIN" android:maxSdkVersion="30"/>
<uses-permission android:name="android.permission.BLUETOOTH_SCAN" android:usesPermissionFlags="neverForLocation"/>
<uses-permission android:name="android.permission.BLUETOOTH_CONNECT"/>
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" android:maxSdkVersion="30"/>

<!-- Camera (barcode) -->
<uses-permission android:name="android.permission.CAMERA"/>

<!-- Storage (backup, image, PDF) -->
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" android:maxSdkVersion="32"/>
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" android:maxSdkVersion="29"/>
<uses-permission android:name="android.permission.READ_MEDIA_IMAGES"/>
```

## 8. Build Configuration

```gradle
android {
    namespace = "com.kasirkiro.kasir_kiro"
    compileSdk = 35
    ndkVersion = flutter.ndkVersion

    defaultConfig {
        applicationId = "com.kasirkiro.kasir_kiro"
        minSdk = 24
        targetSdk = 35
        versionCode = 1
        versionName = "1.0.0"
        multiDexEnabled = true
    }
    buildTypes {
        release {
            minifyEnabled = true
            shrinkResources = true
            proguardFiles ...
        }
    }
}
```

Build commands:
```bash
flutter build apk --release --split-per-abi
```

## 9. Testing Strategy

| Tingkat | Tools | Coverage target |
|---------|-------|-----------------|
| Unit (model, util, repo) | `flutter_test`, `sqflite_common_ffi` (in-memory DB) | 60% repositories, 80% utils |
| Widget | `flutter_test` | Widget kunci: PinPad, CartItem, ProductCard |
| Integration | `integration_test` | Alur happy-path POS → bayar → struk |

## 10. Risiko & Mitigasi

| Risiko | Dampak | Mitigasi |
|--------|--------|----------|
| Bluetooth printer kompatibilitas | Print gagal | Fallback ke PDF; daftar printer yang sudah ditest |
| DB corrupt | Data hilang | Auto-backup sebelum migrasi, manual backup di Settings |
| User lupa PIN admin | Tidak bisa akses admin features | Recovery code yang dicatat saat onboarding |
| Image storage membengkak | Storage penuh | Resize image sebelum simpan, batas ukuran |
| Clock device dimanipulasi | Laporan tanggal salah | Show warning jika jam mundur dari last transaction |

## 11. Roadmap Implementasi (sesuai 11 tahap)

1. ✅ Setup project & dependencies
2. DB layer: schema, migrations, seed
3. Auth: PIN login & role guard
4. Master data: kategori, produk (CRUD + search + barcode)
5. POS: cart + payment flow + simpan tx
6. Printer: ESC/POS Bluetooth + PDF
7. Mode resto: meja, catatan, status order
8. Stok: auto-deduct, opname, movement log
9. Laporan: query agregat + chart + export
10. Settings: profil, backup/restore, factory reset
11. Polish: ikon, splash, build APK rilis
