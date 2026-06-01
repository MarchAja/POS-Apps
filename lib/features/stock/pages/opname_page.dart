import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/product.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../auth/providers/auth_provider.dart';
import '../../products/providers/products_provider.dart';

/// Halaman stok opname — list produk yang track stock, user input stok aktual,
/// sistem catat selisih dan update stok.
class OpnamePage extends ConsumerStatefulWidget {
  const OpnamePage({super.key});

  @override
  ConsumerState<OpnamePage> createState() => _OpnamePageState();
}

class _OpnamePageState extends ConsumerState<OpnamePage> {
  final Map<String, TextEditingController> _ctrls = {};
  final _searchCtrl = TextEditingController();
  String _query = '';
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _ctrls.values) {
      c.dispose();
    }
    _searchCtrl.dispose();
    super.dispose();
  }

  TextEditingController _ctrlFor(Product p) {
    return _ctrls.putIfAbsent(
      p.id,
      () => TextEditingController(text: Formatters.number(p.stock)),
    );
  }

  Future<void> _saveAll(List<Product> products) async {
    final user = ref.read(currentUserProvider);
    if (user == null) return;

    final changes = <Product, double>{};
    for (final p in products) {
      if (!p.trackStock) continue;
      final raw = _ctrls[p.id]?.text ?? '';
      final parsed =
          double.tryParse(raw.replaceAll(',', '.').replaceAll('.', ''));
      if (parsed == null) continue;
      // Compare dengan stok asli — kalau sama, skip
      if ((parsed - p.stock).abs() < 0.0001) continue;
      changes[p] = parsed;
    }

    if (changes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Tidak ada perubahan stok')),
      );
      return;
    }

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Simpan opname?'),
        content: Text(
          '${changes.length} produk akan di-update. '
          'Selisih akan dicatat di riwayat pergerakan stok.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _saving = true);
    int success = 0;
    for (final entry in changes.entries) {
      final r = await ref.read(stockRepositoryProvider).opname(
            productId: entry.key.id,
            actualQty: entry.value,
            userId: user.id,
            note: 'Opname',
          );
      if (r is Ok) success++;
    }

    if (!mounted) return;
    setState(() => _saving = false);
    ref.invalidate(productsProvider);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$success dari ${changes.length} produk ter-update'),
        backgroundColor: success == changes.length
            ? AppColors.success
            : AppColors.warning,
      ),
    );
    if (success > 0 && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final asyncProducts = ref.watch(productsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Stok Opname'),
        actions: [
          TextButton(
            onPressed: _saving
                ? null
                : () {
                    final list =
                        asyncProducts.value?.where((p) => p.trackStock).toList();
                    if (list != null) _saveAll(list);
                  },
            child: _saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Simpan',
                    style: TextStyle(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w700)),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: TextField(
              controller: _searchCtrl,
              decoration: const InputDecoration(
                hintText: 'Cari produk...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) => setState(() => _query = v.toLowerCase()),
            ),
          ),
          Expanded(
            child: asyncProducts.when(
              data: (products) {
                final tracked = products
                    .where((p) =>
                        p.trackStock &&
                        (_query.isEmpty ||
                            p.name.toLowerCase().contains(_query)))
                    .toList();
                if (tracked.isEmpty) {
                  return const EmptyState(
                    icon: Icons.warehouse_outlined,
                    title: 'Tidak ada produk dengan stok',
                    message:
                        'Produk yang lacak stoknya akan muncul di sini.',
                  );
                }
                return ListView.separated(
                  itemCount: tracked.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (_, i) {
                    final p = tracked[i];
                    return ListTile(
                      title: Text(p.name),
                      subtitle: Text(
                        'Sistem: ${Formatters.number(p.stock)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: SizedBox(
                        width: 100,
                        child: TextField(
                          controller: _ctrlFor(p),
                          textAlign: TextAlign.right,
                          keyboardType:
                              const TextInputType.numberWithOptions(
                                  decimal: true),
                          decoration: const InputDecoration(
                            isDense: true,
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 8, vertical: 8),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorView(message: e.toString()),
            ),
          ),
        ],
      ),
    );
  }
}
