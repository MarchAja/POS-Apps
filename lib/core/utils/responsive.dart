import 'package:flutter/widgets.dart';

/// Helper responsive untuk semua merk HP & tablet, portrait & landscape.
///
/// Konvensi breakpoint berdasarkan WIDTH (lebar layar saat orientasi
/// aktif), bukan shortestSide saja. Ini lebih akurat untuk layout 2-kolom
/// di landscape:
///
///  width  | kategori
///  -------|----------
///  < 360  | small phone (e.g. iPhone SE)
///  < 600  | normal phone (e.g. Pixel, iPhone)
///  < 840  | small tablet / phone landscape (e.g. Tab S6 Lite portrait)
///  < 1200 | tablet landscape / small desktop
///  >= 1200| large tablet / desktop
///
/// Untuk deteksi "is tablet", tetap pakai `shortestSide >= 600` mengikuti
/// konvensi Material Design.
class Responsive {
  Responsive._();

  // ─── Width getters ───────────────────────────────────────────────
  static double width(BuildContext c) => MediaQuery.of(c).size.width;
  static double height(BuildContext c) => MediaQuery.of(c).size.height;
  static double shortestSide(BuildContext c) =>
      MediaQuery.of(c).size.shortestSide;

  // ─── Device class (by shortestSide) ──────────────────────────────
  static bool isPhone(BuildContext c) => shortestSide(c) < 600;
  static bool isTablet(BuildContext c) => shortestSide(c) >= 600;
  static bool isLargeTablet(BuildContext c) => shortestSide(c) >= 800;

  // ─── Orientation ────────────────────────────────────────────────
  static bool isLandscape(BuildContext c) =>
      MediaQuery.of(c).orientation == Orientation.landscape;
  static bool isPortrait(BuildContext c) =>
      MediaQuery.of(c).orientation == Orientation.portrait;

  // ─── Layout breakpoints (by current width) ──────────────────────
  /// Layar < 360 lebar — phone kecil (SE, Mi A1, dll). Padding & font diperkecil.
  static bool isCompactPhone(BuildContext c) => width(c) < 360;

  /// Layar < 600 — semua phone portrait standar.
  static bool isNarrow(BuildContext c) => width(c) < 600;

  /// Layar 600-840 — small tablet portrait / phone landscape.
  static bool isMedium(BuildContext c) {
    final w = width(c);
    return w >= 600 && w < 840;
  }

  /// Layar >= 840 — tablet landscape / besar. Pakai split-screen POS.
  static bool isWide(BuildContext c) => width(c) >= 840;

  /// Layar >= 1200 — desktop / tablet besar landscape.
  static bool isExtraWide(BuildContext c) => width(c) >= 1200;

  // ─── Adaptive values ────────────────────────────────────────────

  /// Auto-scale teks untuk tablet supaya tidak terlalu kecil.
  /// Phone = 1.0×, tablet = 1.10–1.20× sesuai ukuran.
  static double textScale(BuildContext c) {
    final s = shortestSide(c);
    if (s >= 800) return 1.20;
    if (s >= 600) return 1.10;
    if (s < 360) return 0.95;
    return 1.0;
  }

  /// Jumlah kolom optimal untuk grid POS — adaptif ke device class
  /// dan orientasi. Phone landscape lebih banyak kolom dari portrait.
  static int posGridColumns(BuildContext c) {
    final w = width(c);
    if (w >= 1200) return 8;
    if (w >= 900) return 6;
    if (w >= 700) return 5;
    if (w >= 500) return 4;
    if (w >= 400) return 3;
    return 2; // very small phone
  }

  /// Jumlah kolom untuk halaman Produk (lebih lega).
  static int productListColumns(BuildContext c) {
    final w = width(c);
    if (w >= 1100) return 3;
    if (w >= 700) return 2;
    return 1;
  }

  /// Padding horizontal default per halaman.
  static double horizontalPadding(BuildContext c) {
    if (isExtraWide(c)) return 32;
    if (isWide(c)) return 24;
    if (isMedium(c)) return 20;
    if (isCompactPhone(c)) return 12;
    return 16;
  }

  /// Maksimal lebar konten untuk form/detail page — biar tidak
  /// terlalu lebar di tablet landscape.
  static double maxContentWidth(BuildContext c) {
    if (isExtraWide(c)) return 1100;
    if (isWide(c)) return 900;
    return double.infinity;
  }

  /// Apakah POS harus tampilkan split-screen (products + cart panel side-by-side)?
  /// Aktif kalau lebar layar >= 840 dan landscape (atau tablet besar portrait).
  static bool useSplitPosLayout(BuildContext c) {
    final w = width(c);
    if (w >= 1000) return true; // tablet besar / landscape
    if (w >= 840 && isLandscape(c)) return true;
    return false;
  }
}
