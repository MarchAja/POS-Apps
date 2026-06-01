import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../data/models/category.dart';
import '../../../data/models/product.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../categories/providers/categories_provider.dart';
import '../../products/providers/products_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/cart_provider.dart';
import '../widgets/pos_summary_banner.dart';
import '../widgets/cart_actions.dart';
import 'cart_page.dart';
import 'payment_page.dart';
import 'pending_orders_page.dart';

class PosPage extends ConsumerStatefulWidget {
  const PosPage({super.key});

  @override
  ConsumerState<PosPage> createState() => _PosPageState();
}

class _PosPageState extends ConsumerState<PosPage> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _scanBarcode() async {
    final code = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _PosBarcodeScanner()),
    );
    if (code == null || code.isEmpty) return;
    final product = await ref
        .read(productRepositoryProvider)
        .getByBarcode(code);
    if (!mounted) return;
    if (product == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Produk dengan barcode "$code" tidak ditemukan')),
      );
      return;
    }
    ref.read(cartProvider.notifier).addProduct(product);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('${product.name} ditambahkan ke keranjang'),
        backgroundColor: AppColors.success,
        duration: const Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final asyncProducts = ref.watch(productsProvider);
    final asyncCats = ref.watch(categoriesProvider);
    final filter = ref.watch(productFilterProvider);
    final cart = ref.watch(cartProvider);
    final asyncRestoMode = ref.watch(isRestoModeProvider);
    final isResto = asyncRestoMode.value ?? false;

    // Sync pajak dari profil toko ke cart secara reactive — kalau user
    // ubah pajak di Settings, cart langsung apply tarif baru.
    ref.listen<AsyncValue<double>>(taxPercentProvider, (prev, next) {
      next.whenData((tax) {
        final cartTax = ref.read(cartProvider).taxPercent;
        if ((cartTax - tax).abs() > 0.0001) {
          ref.read(cartProvider.notifier).setTax(tax);
        }
      });
    });

    // Initial sync — kalau provider sudah punya data saat build pertama
    // (misal dari cache), pastikan cart juga sudah pakai tarif itu.
    final initialTax = ref.read(taxPercentProvider).value;
    if (initialTax != null &&
        (cart.taxPercent - initialTax).abs() > 0.0001) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(cartProvider.notifier).setTax(initialTax);
        }
      });
    }

    return Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        title: const Text('Kasir'),
        actions: [
          if (isResto)
            IconButton(
              icon: const Icon(Icons.bookmark_outline),
              tooltip: 'Pesanan Tertahan',
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const PendingOrdersPage(),
                  ),
                );
              },
            ),
          IconButton(
            icon: const Icon(Icons.qr_code_scanner),
            tooltip: 'Scan Barcode',
            onPressed: _scanBarcode,
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final useSplit = Responsive.useSplitPosLayout(context);
          if (useSplit) {
            return _splitLayout(
              context,
              asyncProducts,
              asyncCats,
              filter,
              cart,
              isResto,
            );
          }
          return _stackedLayout(context, asyncProducts, asyncCats, filter);
        },
      ),
      // Cart bar di bottom hanya untuk layout stacked (phone / tablet portrait).
      // Saat split-screen, cart panel sudah persistent di kanan.
      bottomNavigationBar: (cart.isEmpty || Responsive.useSplitPosLayout(context))
          ? null
          : _CartBottomBar(itemCount: cart.itemCount, total: cart.total),
    );
  }

  /// Layout untuk phone & tablet portrait — column dengan cart bar di bottom.
  Widget _stackedLayout(
    BuildContext context,
    AsyncValue<List<Product>> asyncProducts,
    AsyncValue<List<Category>> asyncCats,
    ProductFilter filter,
  ) {
    return Column(
      children: [
        const PosSummaryBanner(),
        _searchBar(filter),
        _categoryChips(asyncCats, filter),
        const SizedBox(height: 4),
        Expanded(
          child: _productGrid(context, asyncProducts, filter),
        ),
      ],
    );
  }

  /// Layout split-screen untuk tablet landscape — products kiri, cart kanan.
  Widget _splitLayout(
    BuildContext context,
    AsyncValue<List<Product>> asyncProducts,
    AsyncValue<List<Category>> asyncCats,
    ProductFilter filter,
    CartState cart,
    bool isResto,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          flex: 3,
          child: Column(
            children: [
              const PosSummaryBanner(),
              _searchBar(filter),
              _categoryChips(asyncCats, filter),
              const SizedBox(height: 4),
              Expanded(
                child: _productGrid(context, asyncProducts, filter),
              ),
            ],
          ),
        ),
        // Vertical divider
        Container(
          width: 1,
          color: AppColors.border,
        ),
        // Cart panel — persistent di kanan
        Expanded(
          flex: 2,
          child: _SidebarCartPanel(
            cart: cart,
            isResto: isResto,
          ),
        ),
      ],
    );
  }

  Widget _searchBar(ProductFilter filter) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: TextField(
        controller: _searchCtrl,
        decoration: InputDecoration(
          hintText: 'Cari produk...',
          prefixIcon: const Icon(Icons.search),
          suffixIcon: filter.query.isNotEmpty
              ? IconButton(
                  icon: const Icon(Icons.clear),
                  onPressed: () {
                    _searchCtrl.clear();
                    ref
                        .read(productFilterProvider.notifier)
                        .setQuery('');
                  },
                )
              : null,
        ),
        onChanged: (v) =>
            ref.read(productFilterProvider.notifier).setQuery(v),
      ),
    );
  }

  Widget _categoryChips(
      AsyncValue<List<Category>> asyncCats, ProductFilter filter) {
    return asyncCats.maybeWhen(
      data: (cats) {
        if (cats.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 44,
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: const Text('Semua'),
                  selected: filter.categoryId == null,
                  onSelected: (_) => ref
                      .read(productFilterProvider.notifier)
                      .setCategory(null),
                ),
              ),
              ...cats.map((c) => Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(c.name),
                      selected: filter.categoryId == c.id,
                      onSelected: (sel) => ref
                          .read(productFilterProvider.notifier)
                          .setCategory(sel ? c.id : null),
                    ),
                  )),
            ],
          ),
        );
      },
      orElse: () => const SizedBox.shrink(),
    );
  }

  Widget _productGrid(
    BuildContext context,
    AsyncValue<List<Product>> asyncProducts,
    ProductFilter filter,
  ) {
    return asyncProducts.when(
      data: (products) {
        if (products.isEmpty) {
          return EmptyState(
            icon: Icons.inventory_2_outlined,
            title: filter.query.isEmpty
                ? 'Belum ada produk'
                : 'Produk tidak ditemukan',
            message: filter.query.isEmpty
                ? 'Tambahkan produk dari menu Produk.'
                : 'Coba kata kunci atau filter lain.',
          );
        }
        return GridView.builder(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: Responsive.posGridColumns(context),
            childAspectRatio: 0.85,
            crossAxisSpacing: 8,
            mainAxisSpacing: 8,
          ),
          itemCount: products.length,
          itemBuilder: (_, i) => _ProductGridTile(product: products[i]),
        );
      },
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ErrorView(
        message: e.toString(),
        onRetry: () => ref.invalidate(productsProvider),
      ),
    );
  }
}

class _ProductGridTile extends ConsumerWidget {
  const _ProductGridTile({required this.product});
  final Product product;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final outOfStock = product.isOutOfStock;
    final lowStock = product.isLowStock;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          ref.read(cartProvider.notifier).addProduct(product);
          ScaffoldMessenger.of(context).clearSnackBars();
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Row(
                children: [
                  Icon(
                    outOfStock
                        ? Icons.warning_amber_rounded
                        : Icons.check_circle_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      outOfStock
                          ? '${product.name} (stok habis — periksa sebelum bayar)'
                          : '${product.name} ditambahkan',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ),
                ],
              ),
              duration: const Duration(milliseconds: 1100),
              behavior: SnackBarBehavior.floating,
              backgroundColor:
                  outOfStock ? AppColors.warning : AppColors.primary,
              margin: const EdgeInsets.fromLTRB(16, 0, 16, 80),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: outOfStock
                          ? [
                              AppColors.danger.withValues(alpha: 0.18),
                              AppColors.danger.withValues(alpha: 0.06),
                            ]
                          : lowStock
                              ? [
                                  AppColors.warning.withValues(alpha: 0.18),
                                  AppColors.warning.withValues(alpha: 0.06),
                                ]
                              : [
                                  AppColors.primary.withValues(alpha: 0.14),
                                  AppColors.primary.withValues(alpha: 0.04),
                                ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Icon(
                        Icons.shopping_bag_outlined,
                        size: 38,
                        color: outOfStock
                            ? AppColors.danger.withValues(alpha: 0.7)
                            : AppColors.primary,
                      ),
                      if (outOfStock)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.danger,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'HABIS',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        )
                      else if (lowStock)
                        Positioned(
                          top: 4,
                          right: 4,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: AppColors.warning,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: const Text(
                              'SISA',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                product.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  height: 1.2,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                Formatters.currency(product.price),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// Sidebar Cart Panel — untuk split-screen layout di tablet landscape.
// ════════════════════════════════════════════════════════════════════════

class _SidebarCartPanel extends ConsumerWidget {
  const _SidebarCartPanel({
    required this.cart,
    required this.isResto,
  });
  final CartState cart;
  final bool isResto;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keyboardVisible = MediaQuery.viewInsetsOf(context).bottom > 0;

    return SafeArea(
      top: false,
      child: Container(
        color: AppColors.surface,
        child: Column(
          children: [
            _buildHeader(ref),
            if (isResto) _buildTableCard(context, ref),
          // Items list
          Expanded(
            child: cart.isEmpty
                ? const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.shopping_cart_outlined,
                              size: 56, color: AppColors.textHint),
                          SizedBox(height: 12),
                          Text(
                            'Keranjang kosong',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'Tap produk di kiri untuk menambah',
                            style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textHint),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: cart.items.length,
                    separatorBuilder: (_, _) =>
                        const Divider(height: 1, indent: 16, endIndent: 16),
                    itemBuilder: (_, i) {
                      final item = cart.items[i];
                      return ListTile(
                        dense: true,
                        title: Text(
                          item.productName,
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                        subtitle: Text(
                          '${Formatters.number(item.qty)} × ${Formatters.currency(item.price)}',
                          style: const TextStyle(fontSize: 11),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline,
                                  size: 22),
                              onPressed: () => ref
                                  .read(cartProvider.notifier)
                                  .updateQty(i, item.qty - 1),
                              color: AppColors.primary,
                              visualDensity: VisualDensity.compact,
                            ),
                            Text(
                              Formatters.number(item.qty),
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 13,
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_circle_outline,
                                  size: 22),
                              onPressed: () => ref
                                  .read(cartProvider.notifier)
                                  .updateQty(i, item.qty + 1),
                              color: AppColors.primary,
                              visualDensity: VisualDensity.compact,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          // Totals + CTA
          if (cart.isNotEmpty && !keyboardVisible)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  top: BorderSide(
                    color: AppColors.border.withValues(alpha: 0.6),
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _row('Subtotal', Formatters.currency(cart.subtotal)),
                  if (cart.discountAmount > 0)
                    _row(
                      'Diskon',
                      '− ${Formatters.currency(cart.discountAmount)}',
                      color: AppColors.danger,
                    ),
                  if (cart.taxAmount > 0)
                    _row(
                      'Pajak',
                      Formatters.currency(cart.taxAmount),
                    ),
                  const Divider(height: 16),
                  _row(
                    'Total',
                    Formatters.currency(cart.total),
                    bold: true,
                    big: true,
                  ),
                  const SizedBox(height: 12),
                  if (isResto) ...[
                    OutlinedButton.icon(
                      onPressed: () => holdCurrentCart(context, ref),
                      icon: const Icon(Icons.bookmark_outline),
                      label: const Text('Tahan Pesanan'),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const CartPage(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.edit_outlined),
                          label: const Text('Edit'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const PaymentPage(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.payments_outlined),
                          label: const Text('Bayar'),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
      decoration: const BoxDecoration(
        gradient: AppColors.primaryGradient,
      ),
      child: Row(
        children: [
          const Icon(Icons.shopping_cart_rounded, color: Colors.white),
          const SizedBox(width: 8),
          const Text(
            'Keranjang',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const Spacer(),
          if (cart.isNotEmpty)
            TextButton.icon(
              onPressed: () => ref.read(cartProvider.notifier).clear(),
              icon: const Icon(
                Icons.delete_outline,
                color: Colors.white70,
                size: 18,
              ),
              label: const Text(
                'Reset',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTableCard(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 10),
      child: InkWell(
        onTap: () => showCartTableDialog(context, ref),
        borderRadius: BorderRadius.circular(16),
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.primary.withValues(alpha: 0.08),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: AppColors.primary.withValues(alpha: 0.18),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.table_restaurant,
                  color: AppColors.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Nama meja',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      cart.tableNo?.trim().isNotEmpty == true
                          ? cart.tableNo!
                          : 'Belum diisi',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: cart.tableNo?.trim().isNotEmpty == true
                            ? AppColors.textPrimary
                            : AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              TextButton(
                onPressed: () => showCartTableDialog(context, ref),
                child: Text(
                  cart.tableNo?.trim().isNotEmpty == true ? 'Ganti' : 'Isi',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _row(String l, String v,
      {bool bold = false, bool big = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            l,
            style: TextStyle(
              fontSize: big ? 15 : 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
          Text(
            v,
            style: TextStyle(
              fontSize: big ? 18 : 13,
              fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
              color: color ?? (bold ? AppColors.primary : null),
            ),
          ),
        ],
      ),
    );
  }
}



class _CartBottomBar extends StatelessWidget {
  const _CartBottomBar({required this.itemCount, required this.total});
  final int itemCount;
  final int total;

  @override
  Widget build(BuildContext context) {
    // Pakai BottomAppBar widget Flutter yang dirancang khusus untuk slot
    // bottomNavigationBar — sudah handle SafeArea + intrinsic sizing dengan
    // benar sehingga tidak akan over-expand saat nested Scaffold.
    return BottomAppBar(
      color: Colors.transparent,
      elevation: 0,
      padding: EdgeInsets.zero,
      height: 76,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const CartPage()),
            );
          },
          child: Ink(
            decoration: const BoxDecoration(
              gradient: AppColors.primaryGradient,
              boxShadow: [
                BoxShadow(
                  color: Color(0x33000000),
                  blurRadius: 12,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.shopping_cart_rounded,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      Positioned(
                        right: -4,
                        top: -4,
                        child: Container(
                          padding: const EdgeInsets.all(3),
                          constraints: const BoxConstraints(
                              minWidth: 20, minHeight: 20),
                          decoration: BoxDecoration(
                            color: AppColors.accent,
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white, width: 2),
                          ),
                          child: Text(
                            '$itemCount',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$itemCount item dipilih',
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          Formatters.currency(total),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Bayar',
                          style: TextStyle(
                            color: AppColors.primary,
                            fontWeight: FontWeight.w800,
                            fontSize: 13,
                          ),
                        ),
                        SizedBox(width: 4),
                        Icon(
                          Icons.arrow_forward_rounded,
                          color: AppColors.primary,
                          size: 18,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Mini barcode scanner khusus POS — tidak balik ke editor.
class _PosBarcodeScanner extends StatefulWidget {
  const _PosBarcodeScanner();

  @override
  State<_PosBarcodeScanner> createState() => _PosBarcodeScannerState();
}

class _PosBarcodeScannerState extends State<_PosBarcodeScanner> {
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
