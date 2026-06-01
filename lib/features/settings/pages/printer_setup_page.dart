import 'dart:typed_data';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:print_bluetooth_thermal/print_bluetooth_thermal.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../providers/printer_provider.dart';

class PrinterSetupPage extends ConsumerStatefulWidget {
  const PrinterSetupPage({super.key});

  @override
  ConsumerState<PrinterSetupPage> createState() => _PrinterSetupPageState();
}

class _PrinterSetupPageState extends ConsumerState<PrinterSetupPage> {
  List<BluetoothInfo> _devices = [];
  bool _scanning = false;
  String? _connectingMac;
  bool _btEnabled = true;
  bool _testing = false;

  @override
  void initState() {
    super.initState();
    _checkAndScan();
  }

  Future<void> _checkAndScan() async {
    // Request permissions sebelum scan
    final perms = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse, // dibutuhkan di Android <12
    ].request();
    final allGranted = perms.values.every((s) =>
        s == PermissionStatus.granted || s == PermissionStatus.limited);
    if (!allGranted) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Izin Bluetooth/lokasi ditolak. Aktifkan di Setting Android.'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
    await _scan();
  }

  Future<void> _scan() async {
    setState(() => _scanning = true);
    try {
      final printer = ref.read(printerServiceProvider);
      _btEnabled = await printer.isBluetoothOn();
      if (!_btEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Bluetooth belum aktif. Nyalakan dulu.')),
          );
        }
        return;
      }
      _devices = await printer.scanPaired();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal scan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _scanning = false);
    }
  }

  Future<void> _setDefault(BluetoothInfo device) async {
    setState(() => _connectingMac = device.macAdress);
    try {
      final printer = ref.read(printerServiceProvider);
      final result = await printer.connect(device.macAdress);
      if (result is Err && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.failureOrNull!.message),
            backgroundColor: AppColors.danger,
          ),
        );
        return;
      }
      // Save sebagai default
      final settings = ref.read(settingsRepositoryProvider);
      await settings.setMany({
        'default_printer_mac': device.macAdress,
        'default_printer_name': device.name,
      });
      ref.invalidate(defaultPrinterMacProvider);
      ref.invalidate(defaultPrinterNameProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${device.name} terhubung & dijadikan default'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _connectingMac = null);
    }
  }

  Future<void> _testPrint() async {
    setState(() => _testing = true);
    try {
      final printer = ref.read(printerServiceProvider);
      final mac = await ref.read(defaultPrinterMacProvider.future);
      if (!mounted) return;
      if (mac == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Belum ada printer default')),
        );
        return;
      }
      if (!await printer.isConnected) {
        final c = await printer.connect(mac);
        if (c is Err) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(c.failureOrNull!.message)),
            );
          }
          return;
        }
      }
      // Generate simple test bytes
      final profile = await CapabilityProfile.load();
      final gen = Generator(PaperSize.mm58, profile);
      final bytes = <int>[];
      bytes.addAll(gen.text(
        AppConstants.appName.toUpperCase(),
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
        ),
      ));
      bytes.addAll(gen.text(
        'Tes cetak',
        styles: const PosStyles(align: PosAlign.center),
      ));
      bytes.addAll(gen.hr());
      bytes.addAll(gen.text('Ini adalah tes cetak struk thermal.'));
      bytes.addAll(gen.text('Jika baris ini terlihat, printer berfungsi.'));
      bytes.addAll(gen.feed(2));
      bytes.addAll(gen.cut());

      final r = await printer.printBytes(Uint8List.fromList(bytes));
      if (r is Err && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(r.failureOrNull!.message)),
        );
      } else if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Tes cetak berhasil dikirim'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final defaultMac = ref.watch(defaultPrinterMacProvider).value;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Printer Thermal'),
        actions: [
          IconButton(
            icon: _scanning
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.refresh),
            onPressed: _scanning ? null : _scan,
          ),
        ],
      ),
      body: _devices.isEmpty
          ? _emptyState()
          : ListView(
              children: [
                if (defaultMac != null)
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: FilledButton.icon(
                      onPressed: _testing ? null : _testPrint,
                      icon: _testing
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation(Colors.white),
                              ),
                            )
                          : const Icon(Icons.receipt_long),
                      label: const Text('Tes Cetak'),
                    ),
                  ),
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  child: Text(
                    'PRINTER YANG SUDAH DI-PAIR',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textSecondary,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
                ..._devices.map((d) {
                  final isDefault = d.macAdress == defaultMac;
                  return ListTile(
                    leading: Icon(
                      Icons.print,
                      color: isDefault ? AppColors.primary : null,
                    ),
                    title: Text(d.name),
                    subtitle: Text(d.macAdress,
                        style: const TextStyle(fontSize: 11)),
                    trailing: _connectingMac == d.macAdress
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : isDefault
                            ? const Icon(Icons.check_circle,
                                color: AppColors.success)
                            : const Text('Pilih'),
                    onTap: _connectingMac != null
                        ? null
                        : () => _setDefault(d),
                  );
                }),
                const Padding(
                  padding: EdgeInsets.all(16),
                  child: Text(
                    'Catatan: Printer harus dipair dulu lewat pengaturan '
                    'Bluetooth Android sebelum muncul di sini.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              _btEnabled
                  ? Icons.bluetooth_searching
                  : Icons.bluetooth_disabled,
              size: 72,
              color: Colors.grey[400],
            ),
            const SizedBox(height: 16),
            Text(
              _btEnabled
                  ? 'Belum ada printer ter-pair'
                  : 'Bluetooth tidak aktif',
              style: const TextStyle(
                  fontSize: 16, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            const Text(
              'Buka Pengaturan Android → Bluetooth, lalu pair printer thermal '
              'Anda. Setelah ter-pair, kembali ke sini dan tap Refresh.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _scanning ? null : _scan,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }
}
