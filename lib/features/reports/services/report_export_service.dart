import 'dart:io';

import 'package:csv/csv.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:share_plus/share_plus.dart';

import '../../../core/utils/formatters.dart';
import '../../../data/repositories/report_repository.dart';

/// Service untuk export laporan ke CSV dan PDF.
class ReportExportService {
  ReportExportService._();

  /// Export ringkasan + top produk ke CSV lalu share.
  static Future<void> exportCsv({
    required SalesSummary summary,
    required List<TopProduct> topProducts,
    required List<PaymentMethodSummary> payments,
    required DateTime from,
    required DateTime to,
  }) async {
    final rows = <List<String>>[
      ['Laporan Penjualan'],
      ['Periode', '${Formatters.dateShort(from)} - ${Formatters.dateShort(to.subtract(const Duration(days: 1)))}'],
      [],
      ['RINGKASAN'],
      ['Total Penjualan', '${summary.totalRevenue}'],
      ['Laba Kotor', '${summary.grossProfit}'],
      ['Jumlah Transaksi', '${summary.transactionCount}'],
      ['Item Terjual', '${summary.itemCount}'],
      ['Total Diskon', '${summary.totalDiscount}'],
      ['Rata-rata Transaksi', '${summary.avgTransaction}'],
      [],
      ['PRODUK TERLARIS'],
      ['No', 'Nama Produk', 'Qty', 'Revenue'],
      ...topProducts.asMap().entries.map((e) => [
            '${e.key + 1}',
            e.value.productName,
            '${e.value.qty}',
            '${e.value.revenue}',
          ]),
      [],
      ['METODE PEMBAYARAN'],
      ['Metode', 'Total', 'Jumlah Transaksi'],
      ...payments.map((p) => [p.method, '${p.total}', '${p.count}']),
    ];

    final csvStr = const CsvEncoder().convert(rows);
    final dir = await getTemporaryDirectory();
    final fileName = 'laporan_${Formatters.isoDay(from)}_${Formatters.isoDay(to)}.csv';
    final file = File('${dir.path}/$fileName');
    await file.writeAsString(csvStr);

    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Laporan Penjualan'),
    );
  }

  /// Export ringkasan + top produk ke PDF lalu share.
  static Future<void> exportPdf({
    required SalesSummary summary,
    required List<TopProduct> topProducts,
    required List<PaymentMethodSummary> payments,
    required DateTime from,
    required DateTime to,
    String? storeName,
  }) async {
    final pdf = pw.Document();
    final periodText =
        '${Formatters.dateShort(from)} - ${Formatters.dateShort(to.subtract(const Duration(days: 1)))}';

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (ctx) => [
          pw.Header(
            level: 0,
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  storeName ?? 'Laporan Penjualan',
                  style: pw.TextStyle(
                    fontSize: 18,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
                pw.SizedBox(height: 4),
                pw.Text('Periode: $periodText',
                    style: const pw.TextStyle(fontSize: 11)),
              ],
            ),
          ),
          pw.SizedBox(height: 16),
          // Ringkasan
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
            cellAlignment: pw.Alignment.centerLeft,
            data: [
              ['Metrik', 'Nilai'],
              ['Total Penjualan', Formatters.currency(summary.totalRevenue)],
              ['Laba Kotor', Formatters.currency(summary.grossProfit)],
              ['Jumlah Transaksi', '${summary.transactionCount}'],
              ['Item Terjual', Formatters.number(summary.itemCount)],
              ['Total Diskon', Formatters.currency(summary.totalDiscount)],
              ['Rata-rata/Transaksi', Formatters.currency(summary.avgTransaction)],
            ],
          ),
          pw.SizedBox(height: 24),
          pw.Header(level: 1, text: 'Produk Terlaris'),
          if (topProducts.isEmpty)
            pw.Text('Belum ada data')
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              data: [
                ['No', 'Produk', 'Qty', 'Revenue'],
                ...topProducts.asMap().entries.map((e) => [
                      '${e.key + 1}',
                      e.value.productName,
                      Formatters.number(e.value.qty),
                      Formatters.currency(e.value.revenue),
                    ]),
              ],
            ),
          pw.SizedBox(height: 24),
          pw.Header(level: 1, text: 'Metode Pembayaran'),
          if (payments.isEmpty)
            pw.Text('Belum ada data')
          else
            pw.TableHelper.fromTextArray(
              headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold),
              data: [
                ['Metode', 'Total', 'Transaksi'],
                ...payments.map((p) => [
                      p.method,
                      Formatters.currency(p.total),
                      '${p.count}',
                    ]),
              ],
            ),
        ],
      ),
    );

    final dir = await getTemporaryDirectory();
    final fileName = 'laporan_${Formatters.isoDay(from)}_${Formatters.isoDay(to)}.pdf';
    final file = File('${dir.path}/$fileName');
    await file.writeAsBytes(await pdf.save());

    await SharePlus.instance.share(
      ShareParams(files: [XFile(file.path)], text: 'Laporan Penjualan'),
    );
  }
}
