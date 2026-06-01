import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/printer/printer_service.dart';
import '../../../core/providers.dart';

/// Service Bluetooth printer (singleton).
final printerServiceProvider = Provider<BluetoothPrinterService>(
  (_) => BluetoothPrinterService(),
);

/// MAC address printer default yang sudah dipilih user.
final defaultPrinterMacProvider = FutureProvider<String?>((ref) async {
  final settings = ref.watch(settingsRepositoryProvider);
  return settings.get('default_printer_mac');
});

/// Nama printer default (untuk display).
final defaultPrinterNameProvider = FutureProvider<String?>((ref) async {
  final settings = ref.watch(settingsRepositoryProvider);
  return settings.get('default_printer_name');
});

/// Lebar kertas yang dipilih (32 = 58mm, 48 = 80mm).
final receiptWidthProvider = FutureProvider<int>((ref) async {
  final settings = ref.watch(settingsRepositoryProvider);
  return settings.getInt('receipt_width', defaultValue: 32);
});
