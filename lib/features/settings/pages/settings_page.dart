import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/db/app_database.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../auth/providers/auth_provider.dart';
import '../../customers/pages/customers_page.dart';
import '../providers/theme_provider.dart';
import 'about_page.dart';
import 'backup_restore_page.dart';
import 'printer_setup_page.dart';
import 'store_profile_page.dart';
import 'user_management_page.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final isAdmin = ref.watch(isAdminProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Pengaturan')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (user != null) _userHeader(context, user.name, isAdmin),

          _SectionHeader('Toko'),
          _settingsCard([
            _menuTile(
              context,
              icon: Icons.store_rounded,
              iconColor: AppColors.primary,
              title: 'Profil Toko',
              subtitle: 'Nama, alamat, mode bisnis, pajak',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const StoreProfilePage()),
              ),
            ),
            _divider(),
            _menuTile(
              context,
              icon: Icons.people_alt_rounded,
              iconColor: AppColors.info,
              title: 'Pelanggan',
              subtitle: 'Database customer / member',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CustomersPage()),
              ),
            ),
          ]),

          _SectionHeader('Perangkat'),
          _settingsCard([
            _menuTile(
              context,
              icon: Icons.print_rounded,
              iconColor: AppColors.accent,
              title: 'Printer Thermal',
              subtitle: 'Pair, set default, tes cetak',
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const PrinterSetupPage()),
              ),
            ),
          ]),

          _SectionHeader('Tampilan'),
          _settingsCard([
            _themeTile(context, ref),
          ]),

          if (isAdmin) ...[
            _SectionHeader('Data'),
            _settingsCard([
              _menuTile(
                context,
                icon: Icons.cloud_sync_rounded,
                iconColor: AppColors.success,
                title: 'Backup & Restore',
                subtitle: 'Export/import database',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const BackupRestorePage()),
                ),
              ),
              _divider(),
              _menuTile(
                context,
                icon: Icons.manage_accounts_rounded,
                iconColor: AppColors.warning,
                title: 'Kelola User',
                subtitle: 'Tambah/edit kasir, reset PIN',
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute(
                      builder: (_) => const UserManagementPage()),
                ),
              ),
              _divider(),
              _menuTile(
                context,
                icon: Icons.delete_forever_rounded,
                iconColor: AppColors.danger,
                title: 'Reset Aplikasi',
                subtitle: 'Hapus seluruh data dan mulai ulang',
                titleColor: AppColors.danger,
                onTap: () => _confirmReset(context, ref),
              ),
            ]),
          ],

          _SectionHeader('Tentang'),
          _settingsCard([
            _menuTile(
              context,
              icon: Icons.info_rounded,
              iconColor: AppColors.primary,
              title: 'Tentang Aplikasi',
              subtitle: AppConstants.buildByTagline,
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AboutPage()),
              ),
            ),
          ]),

          _SectionHeader('Akun'),
          _settingsCard([
            _menuTile(
              context,
              icon: Icons.logout_rounded,
              iconColor: AppColors.danger,
              title: 'Keluar',
              subtitle: 'Logout & kembali ke halaman login',
              titleColor: AppColors.danger,
              onTap: () => _confirmLogout(context, ref),
            ),
          ]),

          const SizedBox(height: 24),
          Center(
            child: Column(
              children: [
                Text(
                  '${AppConstants.appName} v${AppConstants.appVersion}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  AppConstants.buildByTagline,
                  style: const TextStyle(
                    color: AppColors.textHint,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  // ─── UI helpers ─────────────────────────────────────────────

  Widget _userHeader(BuildContext context, String name, bool isAdmin) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withValues(alpha: 0.3),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Center(
              child: Text(
                name.isNotEmpty ? name[0].toUpperCase() : '?',
                style: const TextStyle(
                  color: AppColors.primary,
                  fontWeight: FontWeight.bold,
                  fontSize: 22,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 10, vertical: 3),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.25),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isAdmin
                            ? Icons.admin_panel_settings_rounded
                            : Icons.point_of_sale_rounded,
                        color: Colors.white,
                        size: 13,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isAdmin ? 'Admin' : 'Kasir',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _settingsCard(List<Widget> children) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Card(
        child: Column(children: children),
      ),
    );
  }

  Widget _menuTile(
    BuildContext context, {
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    Color? titleColor,
  }) {
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: iconColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontWeight: FontWeight.w600,
          color: titleColor,
        ),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12),
      ),
      trailing: const Icon(Icons.chevron_right_rounded,
          color: AppColors.textHint),
      onTap: onTap,
    );
  }

  Widget _divider() => Divider(
        height: 1,
        indent: 68,
        endIndent: 16,
        color: AppColors.border.withValues(alpha: 0.6),
      );

  Widget _themeTile(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          themeMode == ThemeMode.dark
              ? Icons.dark_mode_rounded
              : Icons.light_mode_rounded,
          color: AppColors.primary,
          size: 20,
        ),
      ),
      title: const Text(
        'Tema Gelap',
        style: TextStyle(fontWeight: FontWeight.w600),
      ),
      subtitle: Text(
        themeMode == ThemeMode.dark ? 'Aktif' : 'Nonaktif',
        style: const TextStyle(fontSize: 12),
      ),
      trailing: Switch(
        value: themeMode == ThemeMode.dark,
        onChanged: (dark) {
          ref.read(themeModeProvider.notifier).setTheme(
                dark ? ThemeMode.dark : ThemeMode.light,
              );
        },
      ),
    );
  }

  // ─── Actions ────────────────────────────────────────────────

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Keluar?'),
        content: const Text('Anda akan kembali ke halaman login.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      ref.read(currentUserProvider.notifier).logout();
      context.go(AppRoutes.login);
    }
  }

  Future<void> _confirmReset(BuildContext context, WidgetRef ref) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Aplikasi?',
            style: TextStyle(color: AppColors.danger)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'TINDAKAN INI TIDAK BISA DIBATALKAN.\n\n'
              'Semua data akan dihapus:\n'
              '• Profil toko\n• User & PIN\n• Produk & kategori\n'
              '• Pelanggan\n• Riwayat transaksi & laporan\n• Stok\n\n'
              'Pastikan sudah backup terlebih dahulu.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            const Text('Ketik "RESET" untuk konfirmasi:',
                style: TextStyle(fontSize: 12)),
            const SizedBox(height: 4),
            TextField(
              controller: ctrl,
              autofocus: true,
              decoration: const InputDecoration(hintText: 'RESET'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () {
              if (ctrl.text == 'RESET') {
                Navigator.of(ctx).pop(true);
              } else {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                      content: Text('Ketik RESET dengan tepat')),
                );
              }
            },
            child: const Text('Hapus Semua'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    try {
      await AppDatabase.instance.deleteEverything();
      await AppDatabase.instance.init();
      if (context.mounted) {
        ref.read(currentUserProvider.notifier).logout();
        context.go(AppRoutes.splash);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Aplikasi di-reset. Silakan setup ulang.'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Gagal reset: $e'),
            backgroundColor: AppColors.danger,
          ),
        );
      }
    }
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 8),
      child: Text(
        title.toUpperCase(),
        style: const TextStyle(
          color: AppColors.textSecondary,
          fontSize: 11,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.6,
        ),
      ),
    );
  }
}
