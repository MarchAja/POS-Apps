import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/db/app_database.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/providers.dart';

/// Halaman backup & restore database.
///
/// Backup: copy file database aktif ke external storage / share.
/// Restore: pilih file `.db` lalu replace database aktif (butuh restart app).
class BackupRestorePage extends ConsumerStatefulWidget {
  const BackupRestorePage({super.key});

  @override
  ConsumerState<BackupRestorePage> createState() => _BackupRestorePageState();
}

class _BackupRestorePageState extends ConsumerState<BackupRestorePage> {
  bool _busy = false;
  String? _dbInfo;

  @override
  void initState() {
    super.initState();
    _loadInfo();
  }

  Future<void> _loadInfo() async {
    final docsDir = await getApplicationDocumentsDirectory();
    final dbPath = p.join(docsDir.path, AppConstants.dbFileName);
    final f = File(dbPath);
    if (await f.exists()) {
      final size = await f.length();
      final modified = await f.lastModified();
      setState(() => _dbInfo =
          '${(size / 1024).toStringAsFixed(1)} KB • Modified ${Formatters.dateTime(modified)}');
    }
  }

  Future<void> _backup() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Backup berisi data sensitif'),
        content: const Text(
          'File backup memuat SELURUH data: transaksi, pelanggan, dan '
          'kredensial user (PIN ter-hash). Simpan hanya di tempat pribadi '
          'yang Anda percayai (jangan sebar ke publik / chat umum).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Lanjut backup'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final dbPath = p.join(docsDir.path, AppConstants.dbFileName);
      final src = File(dbPath);
      if (!await src.exists()) {
        _snack('File database tidak ditemukan', isError: true);
        return;
      }
      // Copy ke temp dengan nama berisi tanggal
      final stamp = DateTime.now()
          .toIso8601String()
          .replaceAll(':', '-')
          .substring(0, 19);
      final tmpDir = await getTemporaryDirectory();
      final outPath = p.join(tmpDir.path, 'kasir_by_marchdev_backup_$stamp.db');
      await src.copy(outPath);

      // Share file
      await Share.shareXFiles(
        [XFile(outPath)],
        subject: 'Backup ${AppConstants.appName} $stamp',
      );
    } catch (e) {
      if (mounted) _snack('Gagal backup: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _restore() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Restore database?'),
        content: const Text(
          'Database aktif akan DIGANTI dengan file backup yang Anda pilih.\n\n'
          'Pastikan Anda punya backup terbaru sebelum melanjutkan, dan '
          'tutup aplikasi setelah restore.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.warning),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Lanjutkan'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.any,
        allowMultiple: false,
      );
      if (picked == null || picked.files.isEmpty) return;
      final src = File(picked.files.first.path!);
      if (!await src.exists()) {
        _snack('File tidak valid', isError: true);
        return;
      }

      // Tutup db dulu
      await AppDatabase.instance.close();

      final docsDir = await getApplicationDocumentsDirectory();
      final dbPath = p.join(docsDir.path, AppConstants.dbFileName);
      // Backup current sebelum overwrite (safety)
      final oldFile = File(dbPath);
      if (await oldFile.exists()) {
        await oldFile.copy('$dbPath.before_restore');
      }
      await src.copy(dbPath);

      // Re-init
      await AppDatabase.instance.init();

      // Invalidate semua provider yang cache data
      ref.invalidate(appDatabaseProvider);

      if (mounted) {
        _snack(
          'Database di-restore. Tutup & buka ulang aplikasi.',
          isError: false,
        );
      }
    } catch (e) {
      if (mounted) _snack('Gagal restore: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
      _loadInfo();
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.danger : AppColors.success,
        duration: const Duration(seconds: 4),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Backup & Restore')),
      body: ListView(
        children: [
          if (_dbInfo != null)
            ListTile(
              leading: const Icon(Icons.storage_outlined),
              title: const Text('Database aktif'),
              subtitle: Text(_dbInfo!),
            ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.backup_outlined,
                color: AppColors.primary),
            title: const Text('Buat Backup'),
            subtitle: const Text(
              'Simpan / share file database ke storage atau cloud Anda',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _busy ? null : _backup,
          ),
          ListTile(
            leading: const Icon(Icons.restore, color: AppColors.warning),
            title: const Text('Restore dari Backup'),
            subtitle: const Text(
              'Ganti database aktif dengan file backup. Hati-hati: data saat '
              'ini akan tertimpa.',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: _busy ? null : _restore,
          ),
          if (_busy)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Center(child: CircularProgressIndicator()),
            ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Tips: simpan backup secara berkala (minggu/bulan) di tempat aman '
              '(Google Drive, USB) untuk antisipasi kehilangan device.',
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
}
