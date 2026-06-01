import 'dart:io';

import 'package:csv/csv.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../categories/providers/categories_provider.dart';
import '../providers/products_provider.dart';

/// Halaman import produk dari file CSV.
///
/// Format CSV (header opsional, kolom dipisah `,`):
///   nama, kategori, barcode, harga, modal, stok, lacak_stok
///
/// Contoh:
///   Nasi Goreng,Makanan,,15000,8000,0,false
///   Es Teh,Minuman,8991234567890,5000,2000,100,true
///
/// Kolom minimal: nama dan harga. Sisanya opsional.
class CsvImportPage extends ConsumerStatefulWidget {
  const CsvImportPage({super.key});

  @override
  ConsumerState<CsvImportPage> createState() => _CsvImportPageState();
}

class _ImportRow {
  String name;
  String? categoryName;
  String? barcode;
  int price;
  int cost;
  double stock;
  bool trackStock;
  bool selected = true;
  String? error;

  _ImportRow({
    required this.name,
    this.categoryName,
    this.barcode,
    this.price = 0,
    this.cost = 0,
    this.stock = 0,
    this.trackStock = false,
  });
}

class _CsvImportPageState extends ConsumerState<CsvImportPage> {
  List<_ImportRow> _rows = [];
  bool _loading = false;
  bool _importing = false;
  String? _fileName;

  int get _selectedCount => _rows.where((row) => row.selected).length;

  Future<void> _pickFile() async {
    setState(() {
      _loading = true;
      _rows = [];
      _fileName = null;
    });

    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['csv', 'txt'],
        allowMultiple: false,
      );
      if (picked == null || picked.files.isEmpty) return;

      final file = picked.files.first;
      if (file.path == null) {
        _err('File yang dipilih tidak bisa dibaca.');
        return;
      }

      _fileName = file.name;
      final content = await File(file.path!).readAsString();
      _parse(content);
    } catch (e) {
      _err('Gagal membaca file: $e');
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _parse(String content) {
    try {
      final lines = const CsvDecoder().convert(content);

      if (lines.isEmpty) {
        _err('File kosong');
        return;
      }

      var startIndex = 0;
      if (lines.first.isNotEmpty) {
        final firstCell = lines.first.first?.toString().toLowerCase().trim() ?? '';
        if (firstCell.contains('nama') ||
            firstCell == 'name' ||
            firstCell == 'product') {
          startIndex = 1;
        }
      }

      final parsedRows = <_ImportRow>[];
      for (var index = startIndex; index < lines.length; index++) {
        final columns = lines[index];
        if (columns.isEmpty) continue;

        final name = columns[0]?.toString().trim() ?? '';
        if (name.isEmpty) continue;

        final categoryName =
            columns.length > 1 ? columns[1]?.toString().trim() : null;
        final barcode = columns.length > 2 ? columns[2]?.toString().trim() : null;
        final priceText = columns.length > 3 ? columns[3]?.toString().trim() : '0';
        final costText = columns.length > 4 ? columns[4]?.toString().trim() : '0';
        final stockText = columns.length > 5 ? columns[5]?.toString().trim() : '0';
        final trackStockText =
            columns.length > 6 ? columns[6]?.toString().trim() : 'false';

        final row = _ImportRow(
          name: name,
          categoryName:
              categoryName == null || categoryName.isEmpty ? null : categoryName,
          barcode: barcode == null || barcode.isEmpty ? null : barcode,
          price: _parseInt(priceText),
          cost: _parseInt(costText),
          stock: _parseDouble(stockText),
          trackStock: _parseBool(trackStockText),
        );

        if (row.price < 0) {
          row.error = 'Harga tidak boleh negatif';
        }

        parsedRows.add(row);
      }

      if (parsedRows.isEmpty) {
        _err('Tidak ada baris valid');
        return;
      }

      setState(() => _rows = parsedRows);
    } catch (e) {
      _err('Format CSV tidak valid: $e');
    }
  }

  int _parseInt(String? value) {
    if (value == null || value.isEmpty) return 0;
    final cleaned = value.replaceAll(RegExp(r'[^\d-]'), '');
    return int.tryParse(cleaned) ?? 0;
  }

  double _parseDouble(String? value) {
    if (value == null || value.isEmpty) return 0;
    final cleaned =
        value.replaceAll(',', '.').replaceAll(RegExp(r'[^\d.-]'), '');
    return double.tryParse(cleaned) ?? 0;
  }

  bool _parseBool(String? value) {
    if (value == null) return false;
    final normalized = value.toLowerCase().trim();
    return normalized == 'true' ||
        normalized == '1' ||
        normalized == 'yes' ||
        normalized == 'ya';
  }

  Future<void> _import() async {
    final selectedRows = _rows.where((row) => row.selected && row.error == null).toList();
    if (selectedRows.isEmpty) {
      _err('Tidak ada baris yang dipilih');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Import produk?'),
        content: Text(
          '${selectedRows.length} produk akan ditambahkan ke database.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Import'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _importing = true);

    final categoryRepository = ref.read(categoryRepositoryProvider);
    final productRepository = ref.read(productRepositoryProvider);
    final existingCategories = await categoryRepository.list();
    final categoryByName = <String, String>{
      for (final category in existingCategories)
        category.name.toLowerCase(): category.id,
    };

    var successCount = 0;
    var failedCount = 0;

    for (final row in selectedRows) {
      String? categoryId;
      if (row.categoryName != null) {
        final key = row.categoryName!.toLowerCase();
        categoryId = categoryByName[key];

        if (categoryId == null) {
          final categoryResult =
              await categoryRepository.create(name: row.categoryName!);
          switch (categoryResult) {
            case Ok(value: final category):
              categoryId = category.id;
              categoryByName[key] = category.id;
            case Err():
              failedCount++;
              continue;
          }
        }
      }

      final productResult = await productRepository.create(
        name: row.name,
        categoryId: categoryId,
        barcode: row.barcode,
        price: row.price,
        cost: row.cost,
        stock: row.stock,
        trackStock: row.trackStock,
      );

      switch (productResult) {
        case Ok():
          successCount++;
        case Err():
          failedCount++;
      }
    }

    if (!mounted) return;

    setState(() => _importing = false);

    ref.invalidate(productsProvider);
    ref.invalidate(categoriesProvider);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '$successCount berhasil di-import'
          '${failedCount > 0 ? ', $failedCount gagal' : ''}',
        ),
        backgroundColor:
            failedCount == 0 ? AppColors.success : AppColors.warning,
      ),
    );

    if (successCount > 0) {
      Navigator.of(context).pop();
    }
  }

  void _toggleAllRows() {
    final allSelected = _rows.every((row) => row.selected);
    setState(() {
      for (final row in _rows) {
        row.selected = !allSelected;
      }
    });
  }

  void _err(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: AppColors.danger,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Import Produk dari CSV'),
        actions: [
          if (_rows.isNotEmpty)
            TextButton(
              onPressed: _importing ? null : _import,
              child: _importing
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      'Import ($_selectedCount)',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
            ),
        ],
      ),
      body: _rows.isEmpty ? _emptyState() : _previewList(),
    );
  }

  Widget _emptyState() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        children: [
          const SizedBox(height: 16),
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Icon(
              Icons.upload_file_rounded,
              size: 48,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Pilih File CSV',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Format kolom: nama, kategori, barcode, harga, modal, stok, lacak_stok',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _loading ? null : _pickFile,
            icon: _loading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation(Colors.white),
                    ),
                  )
                : const Icon(Icons.folder_open_rounded),
            label: const Text('Pilih File CSV'),
          ),
          const SizedBox(height: 32),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: const [
                      Icon(
                        Icons.lightbulb_outline,
                        color: AppColors.warning,
                        size: 18,
                      ),
                      SizedBox(width: 8),
                      Text(
                        'Format File',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Contoh isi file CSV:',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'nama,kategori,barcode,harga,modal,stok,lacak_stok\n'
                      'Nasi Goreng,Makanan,,15000,8000,0,false\n'
                      'Es Teh,Minuman,,5000,2000,100,true\n'
                      'Kopi Susu,Minuman,,12000,5000,0,false',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Catatan:\n'
                    '- Baris pertama bisa header (akan otomatis di-skip).\n'
                    '- Kategori yang belum ada akan otomatis dibuat.\n'
                    '- Field minimum: nama dan harga. Lainnya boleh kosong.\n'
                    '- lacak_stok: true/false (default false untuk warung makan).',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _previewList() {
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(12),
          color: AppColors.primarySurface,
          child: Row(
            children: [
              const Icon(
                Icons.description_outlined,
                color: AppColors.primary,
                size: 18,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _fileName ?? 'CSV',
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Text(
                '${_rows.length} baris',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: _toggleAllRows,
                child: Text(
                  _rows.every((row) => row.selected)
                      ? 'Unselect All'
                      : 'Select All',
                  style: const TextStyle(fontSize: 11),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            itemCount: _rows.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, index) {
              final row = _rows[index];
              return CheckboxListTile(
                value: row.selected,
                onChanged: row.error != null
                    ? null
                    : (selected) => setState(() => row.selected = selected ?? false),
                title: Text(
                  row.name,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        if (row.categoryName != null)
                          _chip(row.categoryName!, AppColors.info),
                        if (row.barcode != null)
                          _chip('barcode', AppColors.textSecondary),
                        _chip(Formatters.currency(row.price), AppColors.primary),
                        if (row.trackStock)
                          _chip(
                            'Stok ${Formatters.number(row.stock)}',
                            AppColors.warning,
                          ),
                      ],
                    ),
                    if (row.error != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        row.error!,
                        style: const TextStyle(
                          color: AppColors.danger,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ],
                ),
                controlAffinity: ListTileControlAffinity.leading,
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _chip(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w700,
          color: color,
        ),
      ),
    );
  }
}
