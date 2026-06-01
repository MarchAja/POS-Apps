# Kasir Kiro — Requirements

> Aplikasi kasir (POS) offline berbasis Android untuk retail, warung makan, dan restoran.

---

## 1. Tujuan Produk

Menyediakan aplikasi kasir yang:
- **100% offline** — semua data tersimpan di device, tidak butuh internet untuk transaksi.
- **Multi-mode usaha** — bisa dipakai untuk retail (toko/warung), warung makan, dan restoran dari satu aplikasi.
- **Ringan & cepat** — bisa berjalan lancar di HP Android entry-level (RAM 2 GB).
- **Lengkap** — mencakup transaksi, produk, stok, laporan, dan cetak struk thermal.

## 2. Target Pengguna

| Persona | Kebutuhan utama |
|---------|----------------|
| **Pemilik usaha (Admin)** | Setup produk, lihat laporan, kelola kasir, backup data |
| **Kasir** | Cepat input transaksi, terima pembayaran, cetak struk |
| **Pelayan (mode resto)** | Input pesanan per meja, kirim ke dapur (kitchen status) |

## 3. Platform & Spesifikasi Minimum

- **OS:** Android 7.0 (API 24) ke atas
- **RAM minimum:** 2 GB
- **Storage minimum:** 1 GB free
- **Hardware optional:** Printer thermal Bluetooth (ESC/POS), kamera (untuk scan barcode)

## 4. Fitur Fungsional (MVP)

### 4.1 Autentikasi
- **F-AUTH-1** Login dengan PIN 4–6 digit per user.
- **F-AUTH-2** Role: `admin` (full access) dan `cashier` (terbatas: transaksi, lihat produk).
- **F-AUTH-3** Auto-logout setelah idle X menit (configurable).
- **F-AUTH-4** Reset PIN (admin).

### 4.2 Master Data — Produk
- **F-PROD-1** CRUD produk: nama, kategori, harga jual, harga modal (HPP), stok, barcode, gambar.
- **F-PROD-2** Pencarian by nama atau scan barcode.
- **F-PROD-3** Filter by kategori, status aktif/non-aktif.
- **F-PROD-4** Bulk import produk via CSV.
- **F-PROD-5** Toggle "lacak stok" per produk (untuk produk jasa/non-fisik).

### 4.3 Master Data — Kategori
- **F-CAT-1** CRUD kategori dengan ikon/warna untuk tampilan POS.

### 4.4 Master Data — Pelanggan
- **F-CUST-1** CRUD pelanggan: nama, nomor telp, points (loyalty).
- **F-CUST-2** Pelanggan opsional di transaksi (tidak wajib).

### 4.5 Transaksi (POS)
- **F-POS-1** Tambah item ke keranjang (search nama / scan barcode).
- **F-POS-2** Ubah quantity, hapus item, atau clear keranjang.
- **F-POS-3** Diskon per item (nominal atau persen).
- **F-POS-4** Diskon total transaksi (nominal atau persen).
- **F-POS-5** Hitung pajak (PPN) berdasarkan setting toko (configurable, default 0%).
- **F-POS-6** Multi-metode pembayaran: tunai, QRIS, transfer, kartu.
- **F-POS-7** Split pembayaran (gabung tunai + non-tunai).
- **F-POS-8** Hitung kembalian otomatis untuk pembayaran tunai.
- **F-POS-9** Tahan transaksi (pending) — list pesanan tertahan.
- **F-POS-10** Lanjutkan transaksi tertahan.
- **F-POS-11** Void transaksi (admin only) — kembalikan stok.
- **F-POS-12** Cetak struk thermal Bluetooth ESC/POS.
- **F-POS-13** Bagikan struk via PDF / share intent.

### 4.6 Mode Restoran/Warung Makan (opsional, di-toggle di Settings)
- **F-RESTO-1** Input nomor meja saat transaksi.
- **F-RESTO-2** Catatan per item ("tanpa cabai", "extra pedas", dll).
- **F-RESTO-3** Status pesanan: `open` → `kitchen` → `served` → `paid`.
- **F-RESTO-4** Daftar pesanan aktif per meja.
- **F-RESTO-5** Cetak order ke dapur (struk kitchen) terpisah dari struk pelanggan.

### 4.7 Manajemen Stok
- **F-STOCK-1** Otomatis kurangi stok saat transaksi `paid`.
- **F-STOCK-2** Kembalikan stok saat transaksi `void`.
- **F-STOCK-3** Stok opname manual — admin input stok aktual, sistem catat selisih.
- **F-STOCK-4** Riwayat pergerakan stok (in/out/adjust) per produk.
- **F-STOCK-5** Notifikasi stok minimum (low stock alert).

### 4.8 Laporan
- **F-RPT-1** Penjualan harian, mingguan, bulanan, kustom (date range).
- **F-RPT-2** Top produk terlaris (qty & nominal).
- **F-RPT-3** Laba kotor (revenue – HPP).
- **F-RPT-4** Filter laporan: per kasir, per metode bayar, per kategori.
- **F-RPT-5** Grafik penjualan (line / bar chart).
- **F-RPT-6** Export laporan ke CSV dan PDF.
- **F-RPT-7** Cetak X-Report (shift summary) dan Z-Report (end-of-day).

### 4.9 Pengaturan
- **F-SET-1** Profil toko: nama, alamat, telp, logo (untuk header struk).
- **F-SET-2** Mode bisnis: `retail` / `resto` / `hybrid`.
- **F-SET-3** Pajak default (PPN %).
- **F-SET-4** Currency & locale (default IDR, id_ID).
- **F-SET-5** Kelola printer Bluetooth: scan, pair, set default, tes cetak.
- **F-SET-6** Format struk: lebar (58mm/80mm), font size, footer custom.
- **F-SET-7** Backup database ke file `.db` atau `.json`.
- **F-SET-8** Restore database dari file backup.
- **F-SET-9** Reset data (factory reset) — admin only, dengan konfirmasi.

## 5. Kebutuhan Non-Fungsional

| Aspek | Target |
|-------|--------|
| **Performa** | Layar POS render < 200 ms; transaksi save < 100 ms |
| **Kapasitas** | Mendukung 10.000+ produk, 100.000+ transaksi tanpa lag |
| **APK size** | < 40 MB (release split-per-abi) |
| **RAM idle** | < 150 MB |
| **Reliability** | Transaksi atomic — tidak ada partial save (DB transaction) |
| **Offline** | 100% fungsi inti tetap berjalan tanpa internet |
| **Lokalisasi** | Bahasa Indonesia (default), arsitektur siap multi-bahasa |
| **Aksesibilitas** | Font scalable, contrast ratio WCAG AA |

## 6. Data & Privasi

- Semua data **tersimpan lokal** di device (SQLite di app sandbox).
- **Tidak ada data** yang dikirim ke server eksternal.
- Backup tersimpan di storage user (Documents folder atau yang dipilih).
- PIN user di-hash (SHA-256 + salt), tidak disimpan plain text.

## 7. Out of Scope (Bukan untuk MVP)

- Sinkronisasi multi-device / multi-cabang
- Integrasi payment gateway online
- E-faktur pajak resmi (tax invoice elektronik DJP)
- Mobile money / e-wallet API integration
- Customer-facing display (CFD)
- iOS, Web, Desktop builds

## 8. Asumsi & Constraint

- 1 device = 1 outlet (single-tenant).
- Printer thermal yang didukung: ESC/POS Bluetooth (Generic).
- Time source: jam device — user diharapkan menjaga jam akurat.
- Backup adalah tanggung jawab user (app menyediakan tools, tapi tidak auto-cloud).

## 9. Acceptance Criteria (Definition of Done untuk MVP)

- [ ] Bisa setup toko & user pertama lewat onboarding wizard.
- [ ] Bisa input minimal 100 produk dengan kategori dan barcode.
- [ ] Bisa selesaikan 1 siklus transaksi tunai dari awal sampai struk tercetak (atau PDF tersimpan).
- [ ] Stok ter-update otomatis pasca transaksi.
- [ ] Bisa tampilkan laporan harian dengan benar.
- [ ] Bisa backup & restore data.
- [ ] Tidak ada crash di alur normal pada 3 device test (low/mid/high spec).
- [ ] APK release size < 40 MB.
