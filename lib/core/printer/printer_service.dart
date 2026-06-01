import 'dart:typed_data';

import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../error/failures.dart';
import '../error/result.dart';

/// Wrapper untuk koneksi & print Bluetooth thermal printer (ESC/POS).
class BluetoothPrinterService {
  /// Cek apakah Bluetooth aktif.
  Future<bool> isBluetoothOn() => PrintBluetoothThermal.bluetoothEnabled;

  /// Cek koneksi printer aktif saat ini.
  Future<bool> get isConnected => PrintBluetoothThermal.connectionStatus;

  /// Scan device yang sudah ter-pair.
  Future<List<BluetoothInfo>> scanPaired() async {
    return PrintBluetoothThermal.pairedBluetooths;
  }

  /// Konek ke device Bluetooth dengan MAC address.
  Future<Result<void>> connect(String macAddress) async {
    try {
      final ok =
          await PrintBluetoothThermal.connect(macPrinterAddress: macAddress);
      if (ok) return const Ok(null);
      return const Err(PrinterFailure(
          'Gagal connect — pastikan printer menyala dan dalam jangkauan'));
    } catch (e, st) {
      return Err(PrinterFailure(
        'Error koneksi: $e',
        cause: e,
        stack: st,
      ));
    }
  }

  /// Disconnect dari printer aktif.
  Future<void> disconnect() async {
    try {
      await PrintBluetoothThermal.disconnect;
    } catch (_) {
      // Ignore — sometimes throws if already disconnected
    }
  }

  /// Kirim raw bytes (hasil ESC/POS builder) ke printer.
  Future<Result<void>> printBytes(Uint8List bytes) async {
    try {
      final connected = await isConnected;
      if (!connected) {
        return const Err(PrinterFailure(
            'Printer tidak terhubung. Pair dulu di Pengaturan.'));
      }
      final ok = await PrintBluetoothThermal.writeBytes(bytes);
      if (!ok) {
        return const Err(PrinterFailure('Gagal mengirim data ke printer'));
      }
      return const Ok(null);
    } catch (e, st) {
      return Err(PrinterFailure('Error cetak: $e', cause: e, stack: st));
    }
  }
}
