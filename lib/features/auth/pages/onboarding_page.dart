import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/router/app_router.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/id_generator.dart';
import '../../../data/models/store.dart';
import '../../../data/models/user.dart';
import '../../settings/providers/settings_provider.dart';

/// Wizard onboarding 2 langkah untuk first-run:
/// 1. Setup toko (nama, mode bisnis, pajak)
/// 2. Buat PIN admin
class OnboardingPage extends ConsumerStatefulWidget {
  const OnboardingPage({super.key});

  @override
  ConsumerState<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends ConsumerState<OnboardingPage> {
  final _formKey = GlobalKey<FormState>();
  final _storeName = TextEditingController();
  final _storeAddress = TextEditingController();
  final _storePhone = TextEditingController();
  final _adminName = TextEditingController(text: 'Admin');
  final _pinCtrl = TextEditingController();
  final _pinConfirm = TextEditingController();

  String _businessMode = AppConstants.modeRetail;
  double _taxPercent = 0;
  int _step = 0;
  bool _saving = false;

  @override
  void dispose() {
    _storeName.dispose();
    _storeAddress.dispose();
    _storePhone.dispose();
    _adminName.dispose();
    _pinCtrl.dispose();
    _pinConfirm.dispose();
    super.dispose();
  }

  Future<void> _finish() async {
    if (!_formKey.currentState!.validate()) return;
    if (_pinCtrl.text != _pinConfirm.text) {
      _showError('Konfirmasi PIN tidak cocok');
      return;
    }
    setState(() => _saving = true);
    try {
      final settingsRepo = ref.read(settingsRepositoryProvider);
      final authRepo = ref.read(authRepositoryProvider);
      final now = DateTime.now();

      // Hapus user admin default seed (PIN 123456) — diganti dengan admin custom
      final users = await authRepo.listUsers(activeOnly: false);
      for (final u in users) {
        await authRepo.deactivateUser(u.id);
      }

      // 1. Save store
      await settingsRepo.saveStore(Store(
        id: IdGenerator.uuid(),
        name: _storeName.text.trim(),
        address: _storeAddress.text.trim().isEmpty
            ? null
            : _storeAddress.text.trim(),
        phone: _storePhone.text.trim().isEmpty
            ? null
            : _storePhone.text.trim(),
        taxPercent: _taxPercent,
        businessMode: _businessMode,
        createdAt: now,
        updatedAt: now,
      ));

      // 2. Save settings
      await settingsRepo.setMany({
        'business_mode': _businessMode,
        'tax_percent': _taxPercent.toString(),
      });

      // 3. Buat admin baru
      final created = await authRepo.createUser(
        name: _adminName.text.trim(),
        pin: _pinCtrl.text,
        role: UserRole.admin,
      );
      if (created is Err<User>) {
        _showError(created.failure.message);
        return;
      }

      // 4. Mark first run done
      await settingsRepo.markFirstRunDone();

      // Invalidate cached store provider so app picks up new data
      ref.invalidate(storeProvider);
      ref.invalidate(businessModeProvider);
      ref.invalidate(taxPercentProvider);

      if (!mounted) return;
      context.go(AppRoutes.login);
    } catch (e) {
      _showError('Gagal setup: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: AppColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Stepper(
            type: StepperType.horizontal,
            currentStep: _step,
            onStepContinue: () {
              if (_step == 0) {
                if (_storeName.text.trim().isEmpty) {
                  _showError('Nama toko wajib diisi');
                  return;
                }
                setState(() => _step = 1);
              } else {
                _finish();
              }
            },
            onStepCancel: () {
              if (_step > 0) setState(() => _step -= 1);
            },
            controlsBuilder: (ctx, details) {
              return Padding(
                padding: const EdgeInsets.only(top: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _saving ? null : details.onStepContinue,
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    valueColor: AlwaysStoppedAnimation(
                                        Colors.white)),
                              )
                            : Text(_step == 0 ? 'Lanjut' : 'Selesai'),
                      ),
                    ),
                    if (_step > 0) ...[
                      const SizedBox(width: 12),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _saving ? null : details.onStepCancel,
                          child: const Text('Kembali'),
                        ),
                      ),
                    ],
                  ],
                ),
              );
            },
            steps: [
              Step(
                title: const Text('Toko'),
                isActive: _step >= 0,
                content: _buildStoreStep(),
              ),
              Step(
                title: const Text('PIN Admin'),
                isActive: _step >= 1,
                content: _buildAdminStep(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStoreStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Selamat datang! 👋',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        const Text(
          'Mari setup profil toko Anda dulu.',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _storeName,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nama Toko *',
            hintText: 'Contoh: Warung Bu Sari',
            prefixIcon: Icon(Icons.store_outlined),
          ),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _storeAddress,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Alamat (opsional)',
            prefixIcon: Icon(Icons.location_on_outlined),
          ),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _storePhone,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Nomor Telp (opsional)',
            prefixIcon: Icon(Icons.phone_outlined),
          ),
        ),
        const SizedBox(height: 16),
        const Text('Mode Bisnis',
            style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            _modeChip('Retail', AppConstants.modeRetail, Icons.shopping_bag),
            _modeChip(
                'Resto / Warung', AppConstants.modeResto, Icons.restaurant),
            _modeChip('Gabungan', AppConstants.modeHybrid, Icons.dashboard),
          ],
        ),
        const SizedBox(height: 16),
        TextFormField(
          initialValue: '0',
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Pajak / PPN (%)',
            hintText: '0 = tanpa pajak',
            prefixIcon: Icon(Icons.percent),
          ),
          onChanged: (v) =>
              _taxPercent = double.tryParse(v.replaceAll(',', '.')) ?? 0,
        ),
      ],
    );
  }

  Widget _modeChip(String label, String value, IconData icon) {
    final selected = _businessMode == value;
    return ChoiceChip(
      avatar: Icon(icon,
          size: 16,
          color: selected ? Colors.white : AppColors.textSecondary),
      label: Text(label),
      selected: selected,
      onSelected: (_) => setState(() => _businessMode = value),
      selectedColor: AppColors.primary,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontWeight: FontWeight.w500,
      ),
    );
  }

  Widget _buildAdminStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Buat PIN Admin',
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        const Text(
          'PIN ini akan dipakai untuk login & akses fitur admin.\n'
          'Jangan lupa simpan PIN ini di tempat aman.',
          style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _adminName,
          decoration: const InputDecoration(
            labelText: 'Nama Admin',
            prefixIcon: Icon(Icons.person_outline),
          ),
          validator: (v) =>
              (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _pinCtrl,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 6,
          decoration: const InputDecoration(
            labelText: 'PIN (4–6 digit)',
            prefixIcon: Icon(Icons.lock_outline),
            counterText: '',
          ),
          validator: (v) {
            if (v == null || v.length < 4) return 'Minimal 4 digit';
            if (v.length > 6) return 'Maksimal 6 digit';
            if (!RegExp(r'^\d+$').hasMatch(v)) return 'Hanya boleh angka';
            return null;
          },
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _pinConfirm,
          keyboardType: TextInputType.number,
          obscureText: true,
          maxLength: 6,
          decoration: const InputDecoration(
            labelText: 'Konfirmasi PIN',
            prefixIcon: Icon(Icons.lock_outline),
            counterText: '',
          ),
          validator: (v) {
            if (v == null || v.isEmpty) return 'Wajib diisi';
            if (v != _pinCtrl.text) return 'PIN tidak cocok';
            return null;
          },
        ),
      ],
    );
  }
}
