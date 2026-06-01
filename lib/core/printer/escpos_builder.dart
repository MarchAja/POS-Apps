import 'dart:typed_data';

import 'package:esc_pos_utils_plus/esc_pos_utils_plus.dart';

import '../../data/dao/transaction_dao.dart';
import '../../data/models/store.dart';
import '../utils/formatters.dart';

/// Builder bytes ESC/POS untuk struk transaksi.
///
/// Mendukung lebar kertas 58mm (32 char) atau 80mm (48 char).
class EscPosReceiptBuilder {
  final PaperSize paperSize;
  final int width; // jumlah karakter per baris

  EscPosReceiptBuilder({this.paperSize = PaperSize.mm58})
      : width = paperSize == PaperSize.mm58 ? 32 : 48;

  /// Build bytes lengkap struk transaksi.
  Future<Uint8List> build({
    required Store? store,
    required TransactionDetail detail,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(paperSize, profile);
    final bytes = <int>[];

    final tx = detail.transaction;

    // ─── Header toko ───────────────────────────────────────────
    if (store != null) {
      bytes.addAll(generator.text(
        store.name,
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
          width: PosTextSize.size1,
        ),
      ));
      if (store.address != null && store.address!.isNotEmpty) {
        bytes.addAll(generator.text(
          store.address!,
          styles: const PosStyles(align: PosAlign.center),
        ));
      }
      if (store.phone != null && store.phone!.isNotEmpty) {
        bytes.addAll(generator.text(
          'Telp: ${store.phone}',
          styles: const PosStyles(align: PosAlign.center),
        ));
      }
    }

    bytes.addAll(generator.hr());
    bytes.addAll(_kv(generator, 'No', tx.code));
    bytes.addAll(_kv(generator, 'Tgl', Formatters.dateTime(tx.createdAt)));
    if (tx.tableNo != null) {
      bytes.addAll(_kv(generator, 'Meja', tx.tableNo!));
    }
    bytes.addAll(generator.hr());

    // ─── Items ─────────────────────────────────────────────────
    for (final item in detail.items) {
      bytes.addAll(generator.text(
        item.productName,
        styles: const PosStyles(bold: true),
      ));
      if (item.note != null && item.note!.isNotEmpty) {
        bytes.addAll(generator.text(
          '  ${item.note}',
          styles: const PosStyles(),
        ));
      }
      final qtyPrice =
          '  ${Formatters.number(item.qty)} x ${Formatters.number(item.price)}';
      final subtotal = Formatters.number(item.subtotal);
      bytes.addAll(_pair(generator, qtyPrice, subtotal));
      if (item.discount > 0) {
        bytes.addAll(_pair(
          generator,
          '  Diskon item',
          '-${Formatters.number(item.discount)}',
        ));
      }
    }
    bytes.addAll(generator.hr());

    // ─── Totals ────────────────────────────────────────────────
    bytes.addAll(_pair(
      generator,
      'Subtotal',
      Formatters.number(tx.subtotal),
    ));
    final txDiscount = tx.subtotal - tx.total + tx.taxValue;
    if (txDiscount > 0) {
      bytes.addAll(_pair(
        generator,
        'Diskon',
        '-${Formatters.number(txDiscount)}',
      ));
    }
    if (tx.taxValue > 0) {
      bytes.addAll(_pair(
        generator,
        'Pajak',
        Formatters.number(tx.taxValue),
      ));
    }
    bytes.addAll(_pair(
      generator,
      'TOTAL',
      Formatters.number(tx.total),
      bold: true,
    ));
    bytes.addAll(generator.hr());

    // ─── Pembayaran ────────────────────────────────────────────
    for (final p in detail.payments) {
      bytes.addAll(_pair(
        generator,
        'Bayar (${p.method.label})',
        Formatters.number(p.amount),
      ));
    }
    if (tx.change > 0) {
      bytes.addAll(_pair(
        generator,
        'Kembali',
        Formatters.number(tx.change),
      ));
    }
    bytes.addAll(generator.feed(1));

    // ─── Footer ────────────────────────────────────────────────
    bytes.addAll(generator.text(
      '~ Terima Kasih ~',
      styles: const PosStyles(align: PosAlign.center, bold: true),
    ));
    bytes.addAll(generator.text(
      'Selamat berbelanja kembali',
      styles: const PosStyles(align: PosAlign.center),
    ));
    bytes.addAll(generator.feed(2));
    bytes.addAll(generator.cut());

    return Uint8List.fromList(bytes);
  }

  /// Build pesanan dapur (kitchen order print) — minimal, tanpa harga.
  Future<Uint8List> buildKitchenOrder({
    required TransactionDetail detail,
    required String orderCode,
  }) async {
    final profile = await CapabilityProfile.load();
    final generator = Generator(paperSize, profile);
    final bytes = <int>[];
    final tx = detail.transaction;

    bytes.addAll(generator.text(
      'PESANAN DAPUR',
      styles: const PosStyles(
        align: PosAlign.center,
        bold: true,
        height: PosTextSize.size2,
      ),
    ));
    bytes.addAll(generator.hr());
    bytes.addAll(_kv(generator, 'Order', orderCode));
    bytes.addAll(_kv(generator, 'Tgl', Formatters.dateTime(tx.createdAt)));
    if (tx.tableNo != null) {
      bytes.addAll(generator.text(
        'MEJA ${tx.tableNo}',
        styles: const PosStyles(
          align: PosAlign.center,
          bold: true,
          height: PosTextSize.size2,
        ),
      ));
    }
    bytes.addAll(generator.hr());

    for (final item in detail.items) {
      bytes.addAll(generator.text(
        '${Formatters.number(item.qty)}x  ${item.productName}',
        styles: const PosStyles(bold: true),
      ));
      if (item.note != null && item.note!.isNotEmpty) {
        bytes.addAll(generator.text(
          '   ** ${item.note} **',
        ));
      }
    }
    bytes.addAll(generator.feed(2));
    bytes.addAll(generator.cut());
    return Uint8List.fromList(bytes);
  }

  // ─── Helpers ─────────────────────────────────────────────────

  List<int> _kv(Generator gen, String k, String v) {
    return gen.row([
      PosColumn(text: k, width: 4),
      PosColumn(
        text: v,
        width: 8,
        styles: const PosStyles(align: PosAlign.right),
      ),
    ]);
  }

  List<int> _pair(Generator gen, String left, String right,
      {bool bold = false}) {
    final style = PosStyles(bold: bold);
    return gen.row([
      PosColumn(text: left, width: 7, styles: style),
      PosColumn(
        text: right,
        width: 5,
        styles: PosStyles(bold: bold, align: PosAlign.right),
      ),
    ]);
  }
}
