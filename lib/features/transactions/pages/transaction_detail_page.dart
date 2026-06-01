import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../../core/error/result.dart';
import '../../../core/printer/escpos_builder.dart';
import '../../../core/printer/pdf_receipt.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/dao/transaction_dao.dart';
import '../../../data/models/transaction.dart';
import '../../../data/models/transaction_item.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../auth/providers/auth_provider.dart';
import '../../settings/providers/printer_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/transactions_provider.dart';

class TransactionDetailPage extends ConsumerStatefulWidget {
  const TransactionDetailPage({super.key, required this.transactionId});
  final String transactionId;

  @override
  ConsumerState<TransactionDetailPage> createState() =>
      _TransactionDetailPageState();
}

class _TransactionDetailPageState
    extends ConsumerState<TransactionDetailPage> {
  TransactionDetail? _detail;
  String? _error;
  bool _loading = true;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final detail = await ref
          .read(transactionRepositoryProvider)
          .getDetail(widget.transactionId);
      if (!mounted) return;
      if (detail == null) {
        setState(() {
          _error = 'Transaksi tidak ditemukan';
          _loading = false;
        });
      } else {
        setState(() {
          _detail = detail;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Future<void> _reprint() async {
    final detail = _detail;
    if (detail == null) return;
    setState(() => _busy = true);
    try {
      final printer = ref.read(printerServiceProvider);
      final mac = await ref.read(defaultPrinterMacProvider.future);
      final widthChars = await ref.read(receiptWidthProvider.future);
      final store = await ref.read(storeProvider.future);
      if (!mounted) return;
      if (mac == null) {
        _snack('Belum ada printer default', isError: true);
        return;
      }
      if (!await printer.isConnected) {
        final c = await printer.connect(mac);
        if (c is Err) {
          if (mounted) _snack(c.failureOrNull!.message, isError: true);
          return;
        }
      }
      final builder = EscPosReceiptBuilder(
        paperSize: widthChars >= 48 ? PaperSize.mm80 : PaperSize.mm58,
      );
      final bytes = await builder.build(store: store, detail: detail);
      final r = await printer.printBytes(bytes);
      if (r is Err && mounted) _snack(r.failureOrNull!.message, isError: true);
      if (r is Ok && mounted) _snack('Struk dicetak ulang');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sharePdf() async {
    final detail = _detail;
    if (detail == null) return;
    setState(() => _busy = true);
    try {
      final store = await ref.read(storeProvider.future);
      final bytes =
          await ReceiptPdfGenerator.build(store: store, detail: detail);
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'struk_${detail.transaction.code}.pdf',
      );
    } catch (e) {
      if (mounted) _snack('Gagal: $e', isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _voidTx() async {
    final detail = _detail;
    if (detail == null) return;
    final user = ref.read(currentUserProvider);
    if (user == null || !user.isAdmin) {
      _snack('Hanya admin yang bisa void transaksi', isError: true);
      return;
    }

    final reason = await showDialog<String?>(
      context: context,
      builder: (ctx) {
        final ctrl = TextEditingController();
        return AlertDialog(
          title: const Text('Void Transaksi'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Stok produk akan dikembalikan. Tindakan ini tidak '
                'bisa dibatalkan.',
                style: TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                decoration: const InputDecoration(
                  hintText: 'Alasan (opsional)',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(null),
              child: const Text('Batal'),
            ),
            FilledButton(
              style:
                  FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('Void'),
            ),
          ],
        );
      },
    );
    if (reason == null) return;

    setState(() => _busy = true);
    final result = await ref
        .read(transactionRepositoryProvider)
        .voidTransaction(
          txId: detail.transaction.id,
          voidedBy: user.id,
          reason: reason.isEmpty ? null : reason,
        );
    if (!mounted) return;
    if (result is Err) {
      _snack(result.failureOrNull!.message, isError: true);
    } else {
      _snack('Transaksi di-void & stok dikembalikan');
      ref.invalidate(transactionsProvider);
      await _load();
    }
    if (mounted) setState(() => _busy = false);
  }

  void _snack(String m, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(m),
        backgroundColor: isError ? AppColors.danger : AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = ref.watch(isAdminProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Detail Transaksi'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ErrorView(message: _error!)
              : _buildBody(_detail!, isAdmin),
    );
  }

  Widget _buildBody(TransactionDetail detail, bool isAdmin) {
    final tx = detail.transaction;
    final isVoid = tx.status == TxStatus.void_;
    final isOpen = tx.status == TxStatus.open;

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (isVoid)
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.danger.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.cancel, color: AppColors.danger),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Transaksi di-VOID',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.danger),
                            ),
                            if (tx.voidedAt != null)
                              Text(
                                Formatters.dateFull(tx.voidedAt!),
                                style: const TextStyle(fontSize: 11),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              if (isVoid) const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _row('Kode', tx.code),
                      _row('Tanggal', Formatters.dateFull(tx.createdAt)),
                      if (tx.tableNo != null)
                        _row('Meja', tx.tableNo!),
                      _row('Status',
                          isVoid ? 'Void' : (isOpen ? 'Pending' : 'Lunas')),
                      const Divider(),
                      ...detail.items.map(_itemRow),
                      const Divider(),
                      _row('Subtotal', Formatters.currency(tx.subtotal)),
                      if (tx.subtotal > tx.total - tx.taxValue)
                        _row(
                          'Diskon',
                          '− ${Formatters.currency(tx.subtotal - tx.total + tx.taxValue)}',
                        ),
                      if (tx.taxValue > 0)
                        _row('Pajak', Formatters.currency(tx.taxValue)),
                      _row('Total', Formatters.currency(tx.total),
                          big: true),
                      const Divider(),
                      ...detail.payments.map((p) => _row(
                            'Bayar (${p.method.label})',
                            Formatters.currency(p.amount),
                          )),
                      _row('Kembali', Formatters.currency(tx.change)),
                      if (tx.note != null && tx.note!.isNotEmpty) ...[
                        const Divider(),
                        Text(
                          'Catatan: ${tx.note}',
                          style: const TextStyle(
                              fontStyle: FontStyle.italic, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        // Actions
        Container(
          padding: const EdgeInsets.all(16),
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
          child: SafeArea(
            top: false,
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy || isVoid ? null : _reprint,
                    icon: const Icon(Icons.print),
                    label: const Text('Cetak'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _busy || isVoid ? null : _sharePdf,
                    icon: const Icon(Icons.share),
                    label: const Text('Bagikan'),
                  ),
                ),
                if (isAdmin && !isVoid && !isOpen) ...[
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _voidTx,
                      icon: const Icon(Icons.cancel,
                          color: AppColors.danger),
                      label: const Text('Void',
                          style: TextStyle(color: AppColors.danger)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.danger),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(String l, String v, {bool big = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            l,
            style: TextStyle(
                fontSize: big ? 15 : 12,
                fontWeight: big ? FontWeight.w700 : FontWeight.normal),
          ),
          Text(
            v,
            style: TextStyle(
                fontSize: big ? 15 : 12,
                fontWeight: big ? FontWeight.w700 : FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _itemRow(TransactionItem item) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(item.productName,
              style: const TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w600)),
          if (item.note != null && item.note!.isNotEmpty)
            Text('  ${item.note}',
                style: const TextStyle(
                    fontSize: 11, fontStyle: FontStyle.italic)),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '  ${Formatters.number(item.qty)} × ${Formatters.currency(item.price)}',
                style: const TextStyle(fontSize: 12),
              ),
              Text(
                Formatters.currency(item.subtotal),
                style: const TextStyle(fontSize: 12),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
