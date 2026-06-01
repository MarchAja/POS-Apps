import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/result.dart';
import '../../../core/printer/escpos_builder.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/id_generator.dart';
import '../../../data/dao/transaction_dao.dart';
import '../../../data/models/transaction.dart';
import '../../../data/models/transaction_item.dart';
import '../../settings/providers/printer_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/cart_provider.dart';
import '../widgets/cart_actions.dart';
import 'payment_page.dart';

/// Halaman keranjang — edit qty, diskon item, catatan, diskon total,
/// set meja (mode resto), print dapur, tahan transaksi.
class CartPage extends ConsumerWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    final notifier = ref.read(cartProvider.notifier);
    final asyncRestoMode = ref.watch(isRestoModeProvider);
    final isResto = asyncRestoMode.value ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Keranjang'),
        actions: [
          if (cart.isNotEmpty)
            TextButton(
              onPressed: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (ctx) => AlertDialog(
                    title: const Text('Kosongkan keranjang?'),
                    content: const Text('Semua item akan dihapus.'),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Batal'),
                      ),
                      FilledButton(
                        style: FilledButton.styleFrom(
                            backgroundColor: AppColors.danger),
                        onPressed: () => Navigator.of(ctx).pop(true),
                        child: const Text('Kosongkan'),
                      ),
                    ],
                  ),
                );
                if (ok == true) notifier.clear();
              },
              child: const Text('Kosongkan',
                  style: TextStyle(color: AppColors.danger)),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: cart.isEmpty
            ? const Center(
                child: Padding(
                  padding: EdgeInsets.all(32),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.shopping_cart_outlined,
                          size: 80, color: Colors.grey),
                      SizedBox(height: 16),
                      Text(
                        'Keranjang kosong',
                        style: TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w600),
                      ),
                      SizedBox(height: 8),
                      Text(
                        'Tambahkan produk dari halaman POS.',
                        style: TextStyle(color: AppColors.textSecondary),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                children: [
                  if (isResto) _restoBar(context, ref, cart),
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      itemCount: cart.items.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (_, i) => _CartItemTile(index: i),
                    ),
                  ),
                  _buildTotalsSection(context, ref, cart, isResto),
                ],
              ),
      ),
    );
  }

  Widget _restoBar(BuildContext context, WidgetRef ref, CartState cart) {
    return Container(
      color: AppColors.primary.withValues(alpha: 0.1),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Row(
        children: [
          const Icon(Icons.table_restaurant, color: AppColors.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              cart.tableNo == null
                  ? 'Nama meja belum diisi'
                  : 'Meja ${cart.tableNo}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          TextButton(
            onPressed: () => showCartTableDialog(context, ref),
            child: Text(cart.tableNo == null ? 'Set Meja' : 'Ganti'),
          ),
        ],
      ),
    );
  }

  Future<void> _printKitchen(BuildContext context, WidgetRef ref) async {
    final cart = ref.read(cartProvider);
    if (cart.isEmpty) return;
    try {
      final printer = ref.read(printerServiceProvider);
      final mac = await ref.read(defaultPrinterMacProvider.future);
      if (!context.mounted) return;
      if (mac == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Belum ada printer default. Set di Pengaturan.')),
        );
        return;
      }
      if (!await printer.isConnected) {
        final c = await printer.connect(mac);
        if (c is Err && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(c.failureOrNull!.message)),
          );
          return;
        }
      }
      final widthChars = await ref.read(receiptWidthProvider.future);
      final builder = EscPosReceiptBuilder(
        paperSize: widthChars >= 48 ? PaperSize.mm80 : PaperSize.mm58,
      );
      // Build a "fake" detail dari cart untuk kitchen order
      final now = DateTime.now();
      final fakeTx = PosTransaction(
        id: 'preview',
        code: IdGenerator.kitchenOrderCode(now, 1),
        userId: '',
        tableNo: cart.tableNo,
        createdAt: now,
        subtotal: cart.subtotal,
        total: cart.total,
      );
      // Note: items perlu di-cast — gunakan TransactionItem snapshot dari cart
      final items = cart.items
          .map((it) => TransactionItem(
                id: IdGenerator.uuid(),
                transactionId: 'preview',
                productId: it.productId,
                productName: it.productName,
                qty: it.qty,
                price: it.price,
                cost: it.cost,
                discount: it.discount,
                note: it.note,
                subtotal: it.subtotal,
              ))
          .toList();
      final detail = TransactionDetail(
        transaction: fakeTx,
        items: items,
        payments: const [],
      );
      final bytes = await builder.buildKitchenOrder(
        detail: detail,
        orderCode: fakeTx.code,
      );
      final r = await printer.printBytes(bytes);
      if (!context.mounted) return;
      if (r is Err) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(r.failureOrNull!.message)),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Order dapur dicetak'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _holdOrder(BuildContext context, WidgetRef ref) async {
    await holdCurrentCart(context, ref, popAfterSuccess: true);
  }

  Widget _buildTotalsSection(
    BuildContext context,
    WidgetRef ref,
    CartState cart,
    bool isResto,
  ) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surface,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Diskon
          InkWell(
            onTap: () => _showDiscountSheet(context, ref, cart),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  const Icon(Icons.discount_outlined, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('Diskon')),
                  Text(
                    cart.discountAmount > 0
                        ? '− ${Formatters.currency(cart.discountAmount)}'
                        : 'Tambah diskon',
                    style: TextStyle(
                      color: cart.discountAmount > 0
                          ? AppColors.danger
                          : AppColors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Icon(Icons.chevron_right, size: 18),
                ],
              ),
            ),
          ),
          const Divider(height: 12),
          _line('Subtotal', Formatters.currency(cart.subtotal)),
          if (cart.discountAmount > 0)
            _line('Diskon',
                '− ${Formatters.currency(cart.discountAmount)}',
                color: AppColors.danger),
          if (cart.taxAmount > 0)
            _line('Pajak (${cart.taxPercent.toStringAsFixed(0)}%)',
                Formatters.currency(cart.taxAmount)),
          const SizedBox(height: 4),
          _line('Total', Formatters.currency(cart.total),
              bold: true, big: true),
          const SizedBox(height: 12),
          // Action buttons (resto: extra row)
          if (isResto) ...[
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _printKitchen(context, ref),
                    icon: const Icon(Icons.kitchen, size: 18),
                    label: const Text('Print Dapur'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _holdOrder(context, ref),
                    icon: const Icon(Icons.bookmark_outline, size: 18),
                    label: const Text('Tahan'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
          ],
          FilledButton(
            onPressed: cart.isEmpty
                ? null
                : () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PaymentPage(),
                      ),
                    );
                  },
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 52),
              backgroundColor: AppColors.primary,
            ),
            child: const Text(
              'Lanjut ke Pembayaran',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _line(String label, String value,
      {bool bold = false, bool big = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: big ? 16 : 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: big ? 18 : 13,
              fontWeight: bold ? FontWeight.w700 : FontWeight.w500,
              color: color ?? (bold ? AppColors.primary : null),
            ),
          ),
        ],
      ),
    );
  }

  void _showDiscountSheet(
      BuildContext context, WidgetRef ref, CartState cart) {
    final ctrl = TextEditingController(
        text: cart.discountValue == 0 ? '' : cart.discountValue.toString());
    var type = cart.discountType;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setSheet) {
          // Preset diskon — angkanya ikut tipe (% atau Rp).
          final percentPresets = [5, 10, 15, 20, 25, 50];
          final amountPresets = [
            1000,
            2000,
            5000,
            10000,
            20000,
            50000,
          ];
          final activePresets =
              type == DiscountType.percent ? percentPresets : amountPresets;

          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.discount_outlined,
                          color: AppColors.accent),
                      const SizedBox(width: 8),
                      const Text(
                        'Diskon Transaksi',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  SegmentedButton<DiscountType>(
                    segments: const [
                      ButtonSegment(
                        value: DiscountType.amount,
                        label: Text('Rupiah'),
                        icon: Icon(Icons.attach_money),
                      ),
                      ButtonSegment(
                        value: DiscountType.percent,
                        label: Text('Persen'),
                        icon: Icon(Icons.percent),
                      ),
                    ],
                    selected: {type},
                    onSelectionChanged: (s) {
                      setSheet(() {
                        type = s.first;
                        ctrl.clear();
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  // Preset chips — tap untuk set nilai cepat
                  const Text(
                    'Pilih Cepat',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: activePresets.map((v) {
                      final isSelected = ctrl.text == v.toString();
                      return ChoiceChip(
                        label: Text(
                          type == DiscountType.percent
                              ? '$v%'
                              : Formatters.number(v),
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? Colors.white
                                : AppColors.textPrimary,
                          ),
                        ),
                        selected: isSelected,
                        selectedColor: AppColors.accent,
                        onSelected: (_) {
                          setSheet(() => ctrl.text = v.toString());
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Nominal Custom',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextField(
                    controller: ctrl,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly
                    ],
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                    decoration: InputDecoration(
                      prefixText:
                          type == DiscountType.amount ? 'Rp ' : null,
                      suffixText:
                          type == DiscountType.percent ? '%' : null,
                      hintText: '0',
                    ),
                    onChanged: (_) => setSheet(() {}),
                  ),
                  const SizedBox(height: 24),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () {
                            ref
                                .read(cartProvider.notifier)
                                .setDiscount(value: 0, type: type);
                            Navigator.of(ctx).pop();
                          },
                          icon: const Icon(Icons.delete_outline,
                              color: AppColors.danger),
                          label: const Text(
                            'Hapus',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          onPressed: () {
                            final value = int.tryParse(ctrl.text) ?? 0;
                            ref
                                .read(cartProvider.notifier)
                                .setDiscount(value: value, type: type);
                            Navigator.of(ctx).pop();
                          },
                          icon: const Icon(Icons.check),
                          label: const Text('Terapkan'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        });
      },
    );
  }
}

class _CartItemTile extends ConsumerWidget {
  const _CartItemTile({required this.index});
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cart = ref.watch(cartProvider);
    if (index >= cart.items.length) return const SizedBox.shrink();
    final item = cart.items[index];
    final notifier = ref.read(cartProvider.notifier);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  item.productName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.close, size: 18),
                onPressed: () => notifier.removeAt(index),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
          if (item.note != null && item.note!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                '• ${item.note}',
                style: const TextStyle(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                Formatters.currency(item.price),
                style: const TextStyle(
                    fontSize: 13, color: AppColors.textSecondary),
              ),
              const Spacer(),
              IconButton(
                icon: const Icon(Icons.remove_circle_outline),
                onPressed: () =>
                    notifier.updateQty(index, item.qty - 1),
                color: AppColors.primary,
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  Formatters.number(item.qty),
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, fontSize: 14),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.add_circle_outline),
                onPressed: () =>
                    notifier.updateQty(index, item.qty + 1),
                color: AppColors.primary,
              ),
            ],
          ),
          Row(
            children: [
              TextButton.icon(
                icon: const Icon(Icons.note_outlined, size: 16),
                label: Text(
                  item.note == null || item.note!.isEmpty
                      ? 'Catatan'
                      : 'Edit catatan',
                  style: const TextStyle(fontSize: 12),
                ),
                onPressed: () => _editNote(context, ref, index, item),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                ),
              ),
              const Spacer(),
              Text(
                Formatters.currency(item.subtotal),
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 15),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _editNote(BuildContext context, WidgetRef ref, int index,
      TransactionItem item) async {
    final ctrl = TextEditingController(text: item.note ?? '');
    final newNote = await showDialog<String?>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Catatan Item'),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          decoration: const InputDecoration(
            hintText: 'Contoh: tanpa cabai, extra pedas',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
    if (newNote == null) return;
    ref
        .read(cartProvider.notifier)
        .setItemNote(index, newNote.isEmpty ? null : newNote);
  }
}
