import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'app.dart';
import 'core/constants/app_constants.dart';
import 'core/db/app_database.dart';

/// Entry point Kasir by MarchDev.
///
/// Urutan inisialisasi:
/// 1. Bind Flutter engine
/// 2. Init locale (id_ID) untuk intl
/// 3. Buka database (jalankan migration / seed kalau fresh install)
/// 4. runApp() di dalam ProviderScope
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Tidak lock orientasi — biar HP & tablet bisa portrait dan landscape.

  await initializeDateFormatting(AppConstants.defaultLocale);

  try {
    await AppDatabase.instance.init();
  } catch (e, st) {
    debugPrint('FATAL: gagal init database: $e\n$st');
  }

  runApp(
    const ProviderScope(
      child: KasirKiroApp(),
    ),
  );
}
