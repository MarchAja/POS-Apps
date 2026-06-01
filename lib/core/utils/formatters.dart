import 'package:intl/intl.dart';

import '../constants/app_constants.dart';

/// Formatter umum untuk currency, tanggal, dan angka.
class Formatters {
  Formatters._();

  static final NumberFormat _currency = NumberFormat.currency(
    locale: AppConstants.defaultLocale,
    symbol: '${AppConstants.currencySymbol} ',
    decimalDigits: 0,
  );

  static final NumberFormat _number = NumberFormat.decimalPattern(
    AppConstants.defaultLocale,
  );

  static final DateFormat _dateFull = DateFormat(
    'dd MMMM yyyy, HH:mm',
    AppConstants.defaultLocale,
  );

  static final DateFormat _dateShort = DateFormat(
    'dd/MM/yyyy',
    AppConstants.defaultLocale,
  );

  static final DateFormat _dateTime = DateFormat(
    'dd/MM/yyyy HH:mm',
    AppConstants.defaultLocale,
  );

  static final DateFormat _time = DateFormat(
    'HH:mm',
    AppConstants.defaultLocale,
  );

  static final DateFormat _isoDay = DateFormat('yyyy-MM-dd');

  // ─── Currency ───────────────────────────────────────────────
  /// `15000` → `Rp 15.000`
  static String currency(num value) => _currency.format(value);

  /// `15000` → `15rb`, `1500000` → `1,5jt` (ringkas untuk dashboard)
  static String currencyShort(num value) {
    if (value.abs() >= 1000000) {
      final v = value / 1000000;
      return 'Rp ${v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 1)}jt';
    } else if (value.abs() >= 1000) {
      final v = value / 1000;
      return 'Rp ${v.toStringAsFixed(v.truncateToDouble() == v ? 0 : 1)}rb';
    }
    return currency(value);
  }

  /// Currency tanpa simbol — `15000` → `15.000`
  static String number(num value) => _number.format(value);

  // ─── Tanggal ────────────────────────────────────────────────
  /// `27 Mei 2026, 14:30`
  static String dateFull(DateTime d) => _dateFull.format(d);

  /// `27/05/2026`
  static String dateShort(DateTime d) => _dateShort.format(d);

  /// `27/05/2026 14:30`
  static String dateTime(DateTime d) => _dateTime.format(d);

  /// `14:30`
  static String time(DateTime d) => _time.format(d);

  /// `2026-05-27` (untuk filter / DB query)
  static String isoDay(DateTime d) => _isoDay.format(d);

  // ─── Misc ───────────────────────────────────────────────────
  /// Parse currency string `15.000` atau `Rp 15.000` ke int.
  static int parseCurrency(String input) {
    final cleaned = input.replaceAll(RegExp(r'[^\d-]'), '');
    return int.tryParse(cleaned) ?? 0;
  }
}
