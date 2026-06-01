import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/id_generator.dart';
import '../../../data/models/store.dart';
import '../providers/settings_provider.dart';

class StoreProfilePage extends ConsumerStatefulWidget {
  const StoreProfilePage({super.key});

  @override
  ConsumerState<StoreProfilePage> createState() => _StoreProfilePageState();
}

class _StoreProfilePageState extends ConsumerState<StoreProfilePage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _phone = TextEditingController();
  final _tax = TextEditingController();

  String _mode = AppConstants.modeRetail;
  String? _logoPath;
  bool _loading = true;
  bool _saving = false;
  bool _pickingImage = false;
  Store? _store;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final store = await ref.read(settingsRepositoryProvider).getStore();
    if (!mounted) return;
    setState(() {
      _store = store;
      _name.text = store?.name ?? '';
      _address.text = store?.address ?? '';
      _phone.text = store?.phone ?? '';
      _tax.text = (store?.taxPercent ?? 0).toStringAsFixed(0);
      _mode = store?.businessMode ?? AppConstants.modeRetail;
      _logoPath = store?.logoPath;
      _loading = false;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _address.dispose();
    _phone.dispose();
    _tax.dispose();
    super.dispose();
  }

  /// Pilih gambar dari galeri atau kamera, resize, simpan ke app dir.
  Future<void> _pickLogo({required ImageSource source}) async {
    setState(() => _pickingImage = true);
    try {
      final picker = ImagePicker();
      final picked = await picker.pickImage(
        source: source,
        maxWidth: 512,
        maxHeight: 512,
        imageQuality: 90,
      );
      if (picked == null) return;

      // Decode + resize ke kotak 256x256 (logo struk umumnya kecil)
      final bytes = await picked.readAsBytes();
      final decoded = img.decodeImage(bytes);
      if (decoded == null) {
        _err('Format gambar tidak didukung');
        return;
      }
      final resized = img.copyResizeCropSquare(decoded, size: 256);
      final png = img.encodePng(resized);

      // Simpan ke app docs / logo folder
      final docsDir = await getApplicationDocumentsDirectory();
      final logoDir = Directory(p.join(docsDir.path, 'logo'));
      if (!await logoDir.exists()) {
        await logoDir.create(recursive: true);
      }
      final fileName = 'store_${IdGenerator.uuid()}.png';
      final path = p.join(logoDir.path, fileName);
      await File(path).writeAsBytes(png);

      // Hapus logo lama kalau ada
      if (_logoPath != null && _logoPath!.isNotEmpty) {
        try {
          final oldFile = File(_logoPath!);
          if (await oldFile.exists()) await oldFile.delete();
        } catch (_) {}
      }

      if (!mounted) return;
      setState(() => _logoPath = path);
    } catch (e) {
      if (mounted) _err('Gagal pilih gambar: $e');
    } finally {
      if (mounted) setState(() => _pickingImage = false);
    }
  }

  Future<void> _removeLogo() async {
    if (_logoPath != null) {
      try {
        final f = File(_logoPath!);
        if (await f.exists()) await f.delete();
      } catch (_) {}
    }
    setState(() => _logoPath = null);
  }

  void _showLogoSourceSheet() {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined,
                    color: AppColors.primary),
                title: const Text('Pilih dari Galeri'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickLogo(source: ImageSource.gallery);
                },
              ),
              ListTile(
                leading:
                    const Icon(Icons.camera_alt_outlined,
                        color: AppColors.primary),
                title: const Text('Ambil dari Kamera'),
                onTap: () {
                  Navigator.of(ctx).pop();
                  _pickLogo(source: ImageSource.camera);
                },
              ),
              if (_logoPath != null)
                ListTile(
                  leading:
                      const Icon(Icons.delete_outline, color: AppColors.danger),
                  title: const Text('Hapus Logo',
                      style: TextStyle(color: AppColors.danger)),
                  onTap: () {
                    Navigator.of(ctx).pop();
                    _removeLogo();
                  },
                ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final tax = double.tryParse(_tax.text.replaceAll(',', '.')) ?? 0;
    final now = DateTime.now();
    final store = (_store ??
            Store(
              id: IdGenerator.uuid(),
              name: '',
              createdAt: now,
              updatedAt: now,
            ))
        .copyWith(
      name: _name.text.trim(),
      address: _address.text.trim().isEmpty ? null : _address.text.trim(),
      phone: _phone.text.trim().isEmpty ? null : _phone.text.trim(),
      logoPath: _logoPath,
      taxPercent: tax,
      businessMode: _mode,
      updatedAt: now,
    );

    await ref.read(settingsRepositoryProvider).saveStore(store);
    await ref.read(settingsRepositoryProvider).setMany({
      'business_mode': _mode,
      'tax_percent': tax.toString(),
    });

    if (!mounted) return;
    ref.invalidate(storeProvider);
    ref.invalidate(businessModeProvider);
    ref.invalidate(isRestoModeProvider);
    ref.invalidate(taxPercentProvider);

    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Profil toko tersimpan'),
        backgroundColor: AppColors.success,
      ),
    );
  }

  void _err(String m) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), backgroundColor: AppColors.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Profil Toko')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profil Toko')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // ─── Logo picker ──────────────────────────────────
            Center(
              child: GestureDetector(
                onTap: _pickingImage ? null : _showLogoSourceSheet,
                child: Stack(
                  alignment: Alignment.bottomRight,
                  children: [
                    Container(
                      width: 110,
                      height: 110,
                      decoration: BoxDecoration(
                        color: AppColors.primarySurface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3),
                          width: 2,
                        ),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: _logoPath != null
                          ? Image.file(
                              File(_logoPath!),
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  const Icon(
                                Icons.broken_image_outlined,
                                size: 48,
                                color: AppColors.primary,
                              ),
                            )
                          : const Icon(
                              Icons.add_a_photo_outlined,
                              size: 36,
                              color: AppColors.primary,
                            ),
                    ),
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: _pickingImage
                          ? const SizedBox(
                              width: 14,
                              height: 14,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation(Colors.white),
                              ),
                            )
                          : const Icon(
                              Icons.edit_rounded,
                              size: 14,
                              color: Colors.white,
                            ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Center(
              child: Text(
                'Logo Toko',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            const SizedBox(height: 4),
            const Center(
              child: Text(
                'Tap untuk upload • muncul di header struk',
                style: TextStyle(
                  fontSize: 11,
                  color: AppColors.textHint,
                ),
              ),
            ),
            const SizedBox(height: 24),
            // ─── Form fields ──────────────────────────────────
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Nama Toko *',
                prefixIcon: Icon(Icons.store_outlined),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Alamat',
                prefixIcon: Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: const InputDecoration(
                labelText: 'Nomor Telp',
                prefixIcon: Icon(Icons.phone_outlined),
              ),
            ),
            const SizedBox(height: 24),
            const Text('Mode Bisnis',
                style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              children: [
                _modeChip('Retail', AppConstants.modeRetail,
                    Icons.shopping_bag_outlined),
                _modeChip('Resto', AppConstants.modeResto,
                    Icons.restaurant_outlined),
                _modeChip('Gabungan', AppConstants.modeHybrid,
                    Icons.dashboard_outlined),
              ],
            ),
            const SizedBox(height: 24),
            TextFormField(
              controller: _tax,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'[\d.,]')),
              ],
              decoration: const InputDecoration(
                labelText: 'Pajak / PPN (%)',
                prefixIcon: Icon(Icons.percent),
                helperText: '0 = tanpa pajak',
              ),
            ),
            const SizedBox(height: 32),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        valueColor: AlwaysStoppedAnimation(Colors.white),
                      ),
                    )
                  : const Icon(Icons.save),
              label: const Text('Simpan'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _modeChip(String label, String value, IconData icon) {
    final selected = _mode == value;
    return ChoiceChip(
      avatar: Icon(icon,
          size: 16,
          color: selected ? Colors.white : AppColors.textSecondary),
      label: Text(label),
      selected: selected,
      selectedColor: AppColors.primary,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppColors.textPrimary,
        fontWeight: FontWeight.w500,
      ),
      onSelected: (_) => setState(() => _mode = value),
    );
  }
}
