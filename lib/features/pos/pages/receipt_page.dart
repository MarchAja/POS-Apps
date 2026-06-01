import 'dart:io';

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
import '../../../data/models/transaction_item.dart';
import '../../../shared/widgets/empty_state.dart';
import '../../settings/providers/printer_provider.dart';
import '../../settings/providers/settings_provider.dart';

class ReceiptPage extends ConsumerWidget {
  const ReceiptPage({super.key, required this.transactionId});
  final String transactionId;

  Future<TransactionDetail?> _load(WidgetRef ref) {
    return ref.read(transactionRepositoryProvider).getDetail(transactionId);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Struk'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () =>
              Navigator.of(context).popUntil((r) => r.isFirst),
        ),
      ),
      body: FutureBuilder<TransactionDetail?>(
        future: _load(ref),
        builder: (context, snap) {
          if (snap.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError || snap.data == null) {
            return ErrorView(
              message: snap.error?.toString() ?? 'Transaksi tidak ditemukan',
            );
          }
          return _ReceiptBody(detail: snap.data!);
        },
      ),
    );
  }
}

class _ReceiptBody extends ConsumerStatefulWidget {
  const _ReceiptBody({required this.detail});
  final TransactionDetail detail;

  @override
  ConsumerState<_ReceiptBody> createState() => _ReceiptBodyState();
}

class _ReceiptBodyState extends ConsumerState<_ReceiptBody> {
  bool _printing = false;
  bool _sharing = false;

  Future<void> _printBluetooth() async {
    setState(() => _printing = true);
    try {
      final printer = ref.read(printerServiceProvider);
      final mac = await ref.read(defaultPrinterMacProvider.future);
      final widthChars =
          await ref.read(receiptWidthProvider.future);
      final store = await ref.read(storeProvider.future);

      if (mac == null || mac.isEmpty) {
        if (mounted) {
          _snack(
            'Belum ada printer default. Pair printer di Pengaturan.',
            isError: true,
          );
        }
        return;
      }

      // Pastikan terkoneksi
      if (!await printer.isConnected) {
        final conn = await printer.connect(mac);
        if (conn is Err) {
          if (mounted) _snack(conn.failureOrNull!.message, isError: true);
          return;
        }
      }

      // Build bytes
      final builder = EscPosReceiptBuilder(
        paperSize: widthChars >= 48 ? PaperSize.mm80 : PaperSize.mm58,
      );
      final bytes = await builder.build(
        store: store,
        detail: widget.detail,
      );

      final result = await printer.printBytes(bytes);
      if (result is Err) {
        if (mounted) _snack(result.failureOrNull!.message, isError: true);
      } else {
        if (mounted) _snack('Struk berhasil dicetak');
      }
    } catch (e) {
      if (mounted) _snack('Error: $e', isError: true);
    } finally {
      if (mounted) setState(() => _printing = false);
    }
  }

  Future<void> _shareOrSavePdf() async {
    setState(() => _sharing = true);
    try {
      final store = await ref.read(storeProvider.future);
      final bytes = await ReceiptPdfGenerator.build(
        store: store,
        detail: widget.detail,
      );
      await Printing.sharePdf(
        bytes: bytes,
        filename: 'struk_${widget.detail.transaction.code}.pdf',
      );
    } catch (e) {
      if (mounted) _snack('Gagal generate PDF: $e', isError: true);
    } finally {
      if (mounted) setState(() => _sharing = false);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppColors.danger : AppColors.success,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tx = widget.detail.transaction;
    final storeAsync = ref.watch(storeProvider);

    return Column(
      children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              // Banner sukses
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle,
                        color: AppColors.success, size: 28),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Pembayaran Berhasil',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          if (tx.change > 0)
                            Text(
                              'Kembalian: ${Formatters.currency(tx.change)}',
                              style: const TextStyle(
                                color: AppColors.success,
                                fontSize: 13,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      storeAsync.maybeWhen(
                        data: (store) => Column(
                          children: [
                            if (store?.logoPath != null &&
                                store!.logoPath!.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 8),
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(8),
                                  child: Image.file(
                                    File(store.logoPath!),
                                    width: 64,
                                    height: 64,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) =>
                                        const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                            Text(
                              store?.name ?? '',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            if (store?.address != null)
                              Text(
                                store!.address!,
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 11),
                              ),
                            if (store?.phone != null)
                              Text(
                                'Telp: ${store!.phone!}',
                                textAlign: TextAlign.center,
                                style: const TextStyle(fontSize: 11),
                              ),
                          ],
                        ),
                        orElse: () => const SizedBox.shrink(),
                      ),
                      const Divider(),
                      _row('No. Transaksi', tx.code),
                      _row('Tanggal', Formatters.dateFull(tx.createdAt)),
                      if (tx.tableNo != null) _row('Meja', tx.tableNo!),
                      const Divider(),
                      ...widget.detail.items.map(_itemRow),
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
                      ...widget.detail.payments.map((p) => _row(
                            'Bayar (${p.method.label})',
                            Formatters.currency(p.amount),
                          )),
                      _row('Kembali', Formatters.currency(tx.change)),
                      const SizedBox(height: 8),
                      const Center(
                        child: Text(
                          '— Terima kasih —',
                          style: TextStyle(fontStyle: FontStyle.italic),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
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
                    onPressed: _printing ? null : _printBluetooth,
                    icon: _printing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.print),
                    label: const Text('Cetak'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _sharing ? null : _shareOrSavePdf,
                    icon: _sharing
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.share),
                    label: const Text('Bagikan'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () =>
                        Navigator.of(context).popUntil((r) => r.isFirst),
                    icon: const Icon(Icons.check),
                    label: const Text('Selesai'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _row(String l, String v, {bool big = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(l,
              style: TextStyle(
                fontSize: big ? 14 : 12,
                fontWeight: big ? FontWeight.w700 : FontWeight.normal,
              )),
          Text(
            v,
            style: TextStyle(
              fontSize: big ? 14 : 12,
              fontWeight: big ? FontWeight.w700 : FontWeight.w500,
            ),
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
          Text(
            item.productName,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (item.note != null && item.note!.isNotEmpty)
            Text(
              '  ${item.note}',
              style: const TextStyle(
                fontSize: 11,
                fontStyle: FontStyle.italic,
              ),
            ),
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
