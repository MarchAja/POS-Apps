import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/models/user.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/auth_provider.dart';
import '../widgets/pin_pad.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  String? _error;
  bool _busy = false;
  User? _selectedUser;

  Future<List<User>> _loadUsers() async {
    final repo = ref.read(authRepositoryProvider);
    return repo.listUsers();
  }

  Future<void> _onSubmit(String pin) async {
    final lockout = ref.read(loginLockoutProvider.notifier);
    final locked = lockout.remaining;
    if (locked != null) {
      setState(() => _error =
          'Terlalu banyak percobaan. Coba lagi dalam ${locked.inSeconds} detik.');
      return;
    }
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      final notifier = ref.read(currentUserProvider.notifier);
      final result = _selectedUser != null
          ? await notifier.loginWithName(name: _selectedUser!.name, pin: pin)
          : await notifier.login(pin);

      if (!mounted) return;
      switch (result) {
        case Ok():
          lockout.reset();
          context.go(AppRoutes.home);
        case Err(failure: final f):
          lockout.recordFailure();
          final rem = lockout.remaining;
          setState(() => _error = rem != null
              ? 'Terkunci ${rem.inSeconds} detik — terlalu banyak percobaan.'
              : f.message);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final storeAsync = ref.watch(storeProvider);

    return Scaffold(
      body: SafeArea(
        child: FutureBuilder<List<User>>(
          future: _loadUsers(),
          builder: (context, snap) {
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final users = snap.data!;
            if (users.isEmpty) {
              return _NoUsersView();
            }
            // Auto-select kalau cuma 1 user.
            _selectedUser ??= users.length == 1 ? users.first : null;

            return SingleChildScrollView(
              padding: const EdgeInsets.symmetric(
                  horizontal: 24, vertical: 32),
              child: Column(
                children: [
                  // Header toko
                  storeAsync.when(
                    data: (store) => Column(
                      children: [
                        const Icon(
                          Icons.point_of_sale_rounded,
                          size: 56,
                          color: AppColors.primary,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          store?.name ?? AppConstants.appName,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    loading: () => const SizedBox(height: 80),
                    error: (_, _) => const SizedBox(height: 80),
                  ),
                  const SizedBox(height: 24),

                  // User selector
                  if (users.length > 1) _userSelector(users),

                  // PIN pad
                  PinPad(
                    title: _selectedUser != null
                        ? 'Masuk sebagai ${_selectedUser!.name}'
                        : 'Masukkan PIN',
                    subtitle: _selectedUser == null && users.length > 1
                        ? 'Pilih user terlebih dahulu'
                        : null,
                    minLength: 4,
                    maxLength: 6,
                    errorText: _error,
                    onSubmit: _selectedUser == null && users.length > 1
                        ? (_) {}
                        : _onSubmit,
                  ),
                  if (_busy) ...[
                    const SizedBox(height: 16),
                    const CircularProgressIndicator(),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _userSelector(List<User> users) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: users.map((u) {
          final selected = u.id == _selectedUser?.id;
          return ChoiceChip(
            avatar: Icon(
              u.isAdmin
                  ? Icons.admin_panel_settings_outlined
                  : Icons.person_outline,
              size: 16,
              color:
                  selected ? Colors.white : AppColors.textSecondary,
            ),
            label: Text(u.name),
            selected: selected,
            selectedColor: AppColors.primary,
            labelStyle: TextStyle(
              color: selected ? Colors.white : AppColors.textPrimary,
              fontWeight: FontWeight.w500,
            ),
            onSelected: (_) {
              setState(() {
                _selectedUser = u;
                _error = null;
              });
            },
          );
        }).toList(),
      ),
    );
  }
}

class _NoUsersView extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.warning_amber_rounded,
                size: 64, color: AppColors.warning),
            SizedBox(height: 16),
            Text(
              'Belum ada user',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
            ),
            SizedBox(height: 8),
            Text(
              'Sistem belum punya user aktif. Restart aplikasi atau\n'
              'reset data dari menu pengaturan.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}
