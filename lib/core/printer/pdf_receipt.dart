import 'dart:io';
import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../../data/dao/transaction_dao.dart';
import '../../data/models/store.dart';
import '../utils/formatters.dart';

/// Generator PDF struk untuk share/save.
///
/// Format: 80mm thermal-style (kertas pdf custom 80mm width).
class ReceiptPdfGenerator {
  /// Generate PDF bytes untuk struk.
  static Future<Uint8List> build({
    required Store? store,
    required TransactionDetail detail,
  }) async {
    final pdf = pw.Document();
    final tx = detail.transaction;

    // Logo store kalau ada
    pw.MemoryImage? logoImage;
    if (store?.logoPath != null && store!.logoPath!.isNotEmpty) {
      try {
        final bytes = await File(store.logoPath!).readAsBytes();
        logoImage = pw.MemoryImage(bytes);
      } catch (_) {
        logoImage = null;
      }
    }

    const pageWidth = 80 * PdfPageFormat.mm;
    const margin = 4 * PdfPageFormat.mm;

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat(
          pageWidth,
          double.infinity,
          marginAll: margin,
        ),
        build: (ctx) {
          return pw.Column(
            crossAxisAlignment: pw.CrossAxisAlignment.stretch,
            children: [
              if (store != null) ...[
                if (logoImage != null) ...[
                  pw.Center(
                    child: pw.Container(
                      width: 48,
                      height: 48,
                      child: pw.Image(logoImage, fit: pw.BoxFit.contain),
                    ),
                  ),
                  pw.SizedBox(height: 4),
                ],
                pw.Text(
                  store.name,
                  textAlign: pw.TextAlign.center,
                  style: pw.TextStyle(
                    fontSize: 12,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                if (store.address != null)
                  pw.Text(
                    store.address!,
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 8),
                  ),
                if (store.phone != null)
                  pw.Text(
                    'Telp: ${store.phone}',
                    textAlign: pw.TextAlign.center,
                    style: const pw.TextStyle(fontSize: 8),
                  ),
              ],
              pw.Divider(thickness: 0.5),
              _kv('No', tx.code),
              _kv('Tanggal', Formatters.dateTime(tx.createdAt)),
              if (tx.tableNo != null) _kv('Meja', tx.tableNo!),
              pw.Divider(thickness: 0.5),
              ...detail.items.map((item) => pw.Column(
                    crossAxisAlignment: pw.CrossAxisAlignment.stretch,
                    children: [
                      pw.Text(
                        item.productName,
                        style: pw.TextStyle(
                            fontSize: 9, fontWeight: pw.FontWeight.bold),
                      ),
                      if (item.note != null && item.note!.isNotEmpty)
                        pw.Text(
                          '  ${item.note}',
                          style: pw.TextStyle(
                            fontSize: 8,
                            fontStyle: pw.FontStyle.italic,
                          ),
                        ),
                      pw.Row(
                        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                        children: [
                          pw.Text(
                            '  ${Formatters.number(item.qty)} × ${Formatters.number(item.price)}',
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                          pw.Text(
                            Formatters.number(item.subtotal),
                            style: const pw.TextStyle(fontSize: 8),
                          ),
                        ],
                      ),
                    ],
                  )),
              pw.Divider(thickness: 0.5),
              _pair('Subtotal', Formatters.number(tx.subtotal)),
              if (tx.subtotal > tx.total - tx.taxValue)
                _pair(
                  'Diskon',
                  '-${Formatters.number(tx.subtotal - tx.total + tx.taxValue)}',
                ),
              if (tx.taxValue > 0)
                _pair('Pajak', Formatters.number(tx.taxValue)),
              _pair('TOTAL', Formatters.number(tx.total), bold: true),
              pw.Divider(thickness: 0.5),
              ...detail.payments.map((p) => _pair(
                    'Bayar (${p.method.label})',
                    Formatters.number(p.amount),
                  )),
              if (tx.change > 0)
                _pair('Kembali', Formatters.number(tx.change)),
              pw.SizedBox(height: 8),
              pw.Center(
                child: pw.Text(
                  '~ Terima Kasih ~',
                  style: pw.TextStyle(
                      fontSize: 9, fontWeight: pw.FontWeight.bold),
                ),
              ),
            ],
          );
        },
      ),
    );

    return pdf.save();
  }

  static pw.Widget _kv(String k, String v) {
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(k, style: const pw.TextStyle(fontSize: 8)),
        pw.Text(v, style: const pw.TextStyle(fontSize: 8)),
      ],
    );
  }

  static pw.Widget _pair(String l, String r, {bool bold = false}) {
    final style = pw.TextStyle(
      fontSize: bold ? 10 : 9,
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
    );
    return pw.Row(
      mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
      children: [
        pw.Text(l, style: style),
        pw.Text(r, style: style),
      ],
    );
  }
}
