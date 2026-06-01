import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/category.dart';
import '../../../data/models/product.dart';
import '../../categories/providers/categories_provider.dart';
import '../providers/products_provider.dart';

/// Form tambah / edit produk.
class ProductEditorPage extends ConsumerStatefulWidget {
  const ProductEditorPage({super.key, this.existing});
  final Product? existing;

  @override
  ConsumerState<ProductEditorPage> createState() => _ProductEditorPageState();
}

class _ProductEditorPageState extends ConsumerState<ProductEditorPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _barcode;
  late final TextEditingController _price;
  late final TextEditingController _cost;
  late final TextEditingController _stock;
  late final TextEditingController _minStock;

  String? _categoryId;
  bool _trackStock = true;
  bool _isActive = true;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final p = widget.existing;
    _name = TextEditingController(text: p?.name ?? '');
    _barcode = TextEditingController(text: p?.barcode ?? '');
    _price = TextEditingController(text: (p?.price ?? 0).toString());
    _cost = TextEditingController(text: (p?.cost ?? 0).toString());
    _stock = TextEditingController(text: (p?.stock ?? 0).toString());
    _minStock = TextEditingController(text: (p?.minStock ?? 0).toString());
    _categoryId = p?.categoryId;
    // Default track_stock = false untuk produk baru (cocok untuk warung
    // makan/restoran). User aktifkan manual untuk produk retail.
    _trackStock = p?.trackStock ?? false;
    _isActive = p?.isActive ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _barcode.dispose();
    _price.dispose();
    _cost.dispose();
    _stock.dispose();
    _minStock.dispose();
    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _BarcodeScannerPage()),
    );
    if (code != null && code.isNotEmpty) {
      setState(() => _barcode.text = code);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    final repo = ref.read(productRepositoryProvider);
    final price = int.tryParse(_price.text) ?? 0;
    final cost = int.tryParse(_cost.text) ?? 0;
    final stock = double.tryParse(_stock.text.replaceAll(',', '.')) ?? 0;
    final minStock =
        double.tryParse(_minStock.text.replaceAll(',', '.')) ?? 0;

    final result = widget.existing == null
        ? await repo.create(
            name: _name.text,
            categoryId: _categoryId,
            barcode: _barcode.text,
            price: price,
            cost: cost,
            stock: stock,
            trackStock: _trackStock,
            minStock: minStock,
          )
        : await repo.update(widget.existing!.copyWith(
            name: _name.text,
            categoryId: _categoryId,
            barcode: _barcode.text.trim().isEmpty
                ? null
                : _barcode.text.trim(),
            price: price,
            cost: cost,
            stock: stock,
            trackStock: _trackStock,
            minStock: minStock,
            isActive: _isActive,
          ));

    if (!mounted) return;
    if (result is Err) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.failureOrNull!.message)),
      );
      return;
    }
    ref.invalidate(productsProvider);
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final asyncCats = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(
        title:
            Text(widget.existing == null ? 'Tambah Produk' : 'Edit Produk'),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextFormField(
                controller: _name,
                textCapitalization: TextCapitalization.words,
                decoration: const InputDecoration(
                  labelText: 'Nama Produk *',
                  prefixIcon: Icon(Icons.shopping_bag_outlined),
                ),
                validator: (v) =>
                    (v == null || v.trim().isEmpty) ? 'Wajib diisi' : null,
              ),
              const SizedBox(height: 12),
              asyncCats.when(
                data: (cats) =>
                    _categoryDropdown(cats),
                loading: () =>
                    const LinearProgressIndicator(),
                error: (e, _) => Text('Gagal load kategori: $e'),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _barcode,
                      decoration: const InputDecoration(
                        labelText: 'Barcode',
                        prefixIcon: Icon(Icons.qr_code),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: _scanBarcode,
                    icon: const Icon(Icons.qr_code_scanner),
                    tooltip: 'Scan barcode',
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _moneyField(
                      controller: _price,
                      label: 'Harga Jual *',
                      icon: Icons.sell_outlined,
                      validate: true,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _moneyField(
                      controller: _cost,
                      label: 'Harga Modal',
                      icon: Icons.shopping_cart_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              SwitchListTile(
                value: _trackStock,
                onChanged: (v) => setState(() => _trackStock = v),
                title: const Text('Lacak Stok'),
                subtitle: const Text(
                  'Matikan untuk produk jasa atau item non-fisik',
                ),
              ),
              if (_trackStock) ...[
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _stock,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Stok Awal',
                          prefixIcon: Icon(Icons.warehouse_outlined),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextFormField(
                        controller: _minStock,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Min Stok',
                          prefixIcon: Icon(Icons.warning_amber),
                          helperText: 'Untuk alert stok rendah',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
              if (widget.existing != null) ...[
                const SizedBox(height: 8),
                SwitchListTile(
                  value: _isActive,
                  onChanged: (v) => setState(() => _isActive = v),
                  title: const Text('Produk Aktif'),
                  subtitle: const Text(
                    'Matikan untuk menyembunyikan dari katalog POS',
                  ),
                ),
              ],
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor:
                              AlwaysStoppedAnimation(Colors.white),
                        ),
                      )
                    : const Text('Simpan'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _categoryDropdown(List<Category> cats) {
    return DropdownButtonFormField<String?>(
      initialValue: _categoryId,
      decoration: const InputDecoration(
        labelText: 'Kategori',
        prefixIcon: Icon(Icons.category_outlined),
      ),
      items: [
        const DropdownMenuItem(value: null, child: Text('— Tanpa kategori —')),
        ...cats.map((c) => DropdownMenuItem(value: c.id, child: Text(c.name))),
      ],
      onChanged: (v) => setState(() => _categoryId = v),
    );
  }

  Widget _moneyField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    bool validate = false,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        prefixText: 'Rp ',
        helperText: controller.text.isNotEmpty
            ? Formatters.currency(int.tryParse(controller.text) ?? 0)
            : null,
      ),
      onChanged: (_) => setState(() {}),
      validator: validate
          ? (v) {
              if (v == null || v.isEmpty) return 'Wajib diisi';
              final n = int.tryParse(v);
              if (n == null) return 'Tidak valid';
              if (n < 0) return 'Tidak boleh negatif';
              return null;
            }
          : null,
    );
  }
}

/// Halaman untuk scan barcode.
class _BarcodeScannerPage extends StatefulWidget {
  const _BarcodeScannerPage();

  @override
  State<_BarcodeScannerPage> createState() => _BarcodeScannerPageState();
}

class _BarcodeScannerPageState extends State<_BarcodeScannerPage> {
  final MobileScannerController _ctrl = MobileScannerController();
  bool _detected = false;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Scan Barcode'),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            onPressed: () => _ctrl.toggleTorch(),
          ),
          IconButton(
            icon: const Icon(Icons.cameraswitch),
            onPressed: () => _ctrl.switchCamera(),
          ),
        ],
      ),
      body: Stack(
        children: [
          MobileScanner(
            controller: _ctrl,
            onDetect: (capture) {
              if (_detected) return;
              final code = capture.barcodes.firstOrNull?.rawValue;
              if (code == null || code.isEmpty) return;
              _detected = true;
              Navigator.of(context).pop(code);
            },
          ),
          // Overlay frame
          Center(
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.primary, width: 3),
                borderRadius: BorderRadius.circular(16),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
