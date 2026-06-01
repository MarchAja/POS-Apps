import 'package:sqflite/sqflite.dart';

import '../constants/app_constants.dart';
import '../utils/id_generator.dart';

/// Mengisi data awal saat database baru dibuat:
/// - 3 kategori contoh (boleh dihapus user)
/// - Settings default
/// Admin TIDAK di-seed: dibuat user lewat onboarding dengan PIN sendiri.
class SeedData {
  SeedData._();

  static Future<void> populate(Database db) async {
    final now = DateTime.now().toIso8601String();
    await db.transaction((txn) async {
      // Catatan: TIDAK ada admin default. Admin pertama dibuat user via
      // onboarding (first-run) dengan PIN pilihan sendiri — hindari kredensial
      // default yang mudah ditebak.

      // ─── Kategori contoh ─────────────────────────────────────
      const categories = [
        {'name': 'Makanan', 'color': 0xFFEF5350, 'icon': 'restaurant'},
        {'name': 'Minuman', 'color': 0xFF42A5F5, 'icon': 'local_drink'},
        {'name': 'Lainnya', 'color': 0xFF66BB6A, 'icon': 'category'},
      ];
      for (var i = 0; i < categories.length; i++) {
        final c = categories[i];
        await txn.insert('categories', {
          'id': IdGenerator.uuid(),
          'name': c['name'],
          'color': c['color'],
          'icon': c['icon'],
          'sort_order': i,
          'created_at': now,
        });
      }

      // ─── Settings default ────────────────────────────────────
      const settings = {
        'business_mode': AppConstants.modeRetail,
        'tax_percent': '0',
        'currency': AppConstants.currencyCode,
        'locale': AppConstants.defaultLocale,
        'receipt_width': '32', // 58mm
        'first_run': 'true',
      };
      for (final entry in settings.entries) {
        await txn.insert('settings', {
          'key': entry.key,
          'value': entry.value,
        });
      }
    });
  }
}
