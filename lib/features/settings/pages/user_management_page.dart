import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/user.dart';
import '../../auth/providers/auth_provider.dart';

class UserManagementPage extends ConsumerStatefulWidget {
  const UserManagementPage({super.key});

  @override
  ConsumerState<UserManagementPage> createState() =>
      _UserManagementPageState();
}

class _UserManagementPageState extends ConsumerState<UserManagementPage> {
  List<User> _users = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final users =
        await ref.read(authRepositoryProvider).listUsers(activeOnly: true);
    if (!mounted) return;
    setState(() {
      _users = users;
      _loading = false;
    });
  }

  Future<void> _showEditor({User? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final pinCtrl = TextEditingController();
    UserRole role = existing?.role ?? UserRole.cashier;
    final isEdit = existing != null;

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setDialog) {
          return AlertDialog(
            title: Text(isEdit ? 'Edit User' : 'Tambah User'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: pinCtrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    obscureText: true,
                    maxLength: 6,
                    decoration: InputDecoration(
                      labelText: isEdit
                          ? 'PIN baru (kosongkan = tidak diubah)'
                          : 'PIN (4–6 digit)',
                      prefixIcon: const Icon(Icons.lock_outline),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('Role',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      ChoiceChip(
                        label: const Text('Admin'),
                        selected: role == UserRole.admin,
                        onSelected: (_) =>
                            setDialog(() => role = UserRole.admin),
                      ),
                      ChoiceChip(
                        label: const Text('Kasir'),
                        selected: role == UserRole.cashier,
                        onSelected: (_) =>
                            setDialog(() => role = UserRole.cashier),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () async {
                  final name = nameCtrl.text.trim();
                  if (name.isEmpty) return;
                  final repo = ref.read(authRepositoryProvider);

                  if (isEdit) {
                    // Rename
                    if (name != existing.name) {
                      final r = await repo.renameUser(
                          userId: existing.id, newName: name);
                      if (r is Err && ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                              content: Text(r.failureOrNull!.message)),
                        );
                        return;
                      }
                    }
                    // Reset PIN kalau diisi
                    if (pinCtrl.text.isNotEmpty) {
                      final r = await repo.resetPin(
                          userId: existing.id, newPin: pinCtrl.text);
                      if (r is Err && ctx.mounted) {
                        ScaffoldMessenger.of(ctx).showSnackBar(
                          SnackBar(
                              content: Text(r.failureOrNull!.message)),
                        );
                        return;
                      }
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop(true);
                  } else {
                    final r = await repo.createUser(
                      name: name,
                      pin: pinCtrl.text,
                      role: role,
                    );
                    if (r is Err && ctx.mounted) {
                      ScaffoldMessenger.of(ctx).showSnackBar(
                        SnackBar(content: Text(r.failureOrNull!.message)),
                      );
                      return;
                    }
                    if (ctx.mounted) Navigator.of(ctx).pop(true);
                  }
                },
                child: const Text('Simpan'),
              ),
            ],
          );
        });
      },
    );

    if (saved == true) await _load();
  }

  Future<void> _confirmDeactivate(User user) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Nonaktifkan user?'),
        content: Text(
          '${user.name} tidak bisa login lagi. '
          'Riwayat transaksi tetap tersimpan.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Nonaktifkan'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final r = await ref.read(authRepositoryProvider).deactivateUser(user.id);
    if (r is Err && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(r.failureOrNull!.message)),
      );
      return;
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Kelola User')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEditor(),
        icon: const Icon(Icons.add),
        label: const Text('Tambah User'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              itemCount: _users.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (_, i) {
                final u = _users[i];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: u.isAdmin
                        ? AppColors.primary
                        : AppColors.surfaceVariant,
                    child: Text(
                      u.name.isNotEmpty ? u.name[0].toUpperCase() : '?',
                      style: TextStyle(
                        color: u.isAdmin
                            ? Colors.white
                            : AppColors.textPrimary,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  title: Row(
                    children: [
                      Expanded(child: Text(u.name)),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: u.isAdmin
                              ? AppColors.primary.withValues(alpha: 0.15)
                              : AppColors.surfaceVariant,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          u.isAdmin ? 'Admin' : 'Kasir',
                          style: TextStyle(
                            color: u.isAdmin
                                ? AppColors.primary
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w700,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  subtitle: u.lastLoginAt != null
                      ? Text(
                          'Login terakhir: ${Formatters.dateFull(u.lastLoginAt!)}',
                          style: const TextStyle(fontSize: 11),
                        )
                      : null,
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'edit') _showEditor(existing: u);
                      if (v == 'deactivate') _confirmDeactivate(u);
                    },
                    itemBuilder: (_) => [
                      const PopupMenuItem(
                          value: 'edit',
                          child: Text('Edit / Reset PIN')),
                      // Cegah nonaktifkan diri sendiri
                      if (u.id !=
                          ref.read(currentUserProvider)?.id)
                        const PopupMenuItem(
                          value: 'deactivate',
                          child: Text(
                            'Nonaktifkan',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}
