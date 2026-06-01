import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/responsive.dart';
import '../../../data/models/category.dart';
import '../../../shared/widgets/empty_state.dart';
import '../providers/categories_provider.dart';

class CategoriesPage extends ConsumerWidget {
  const CategoriesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncCategories = ref.watch(categoriesProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Kategori')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showEditor(context, ref, null),
        icon: const Icon(Icons.add),
        label: const Text('Tambah'),
      ),
      body: asyncCategories.when(
        data: (cats) {
          if (cats.isEmpty) {
            return EmptyState(
              icon: Icons.category_outlined,
              title: 'Belum ada kategori',
              message: 'Tambah kategori untuk mengelompokkan produk.',
              action: FilledButton.icon(
                onPressed: () => _showEditor(context, ref, null),
                icon: const Icon(Icons.add),
                label: const Text('Tambah Kategori'),
              ),
            );
          }
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: Responsive.maxContentWidth(context),
              ),
              child: ListView.separated(
                padding: const EdgeInsets.only(bottom: 80),
                itemCount: cats.length,
                separatorBuilder: (_, _) =>
                    const Divider(height: 1, indent: 72),
            itemBuilder: (_, i) {
              final c = cats[i];
              final color =
                  c.color != null ? Color(c.color!) : AppColors.primary;
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.15),
                  child: Icon(Icons.label, color: color),
                ),
                title: Text(c.name),
                trailing: PopupMenuButton<String>(
                  onSelected: (v) {
                    if (v == 'edit') _showEditor(context, ref, c);
                    if (v == 'delete') _confirmDelete(context, ref, c);
                  },
                  itemBuilder: (_) => const [
                    PopupMenuItem(value: 'edit', child: Text('Edit')),
                    PopupMenuItem(
                      value: 'delete',
                      child: Text('Hapus',
                          style: TextStyle(color: AppColors.danger)),
                    ),
                  ],
                ),
                onTap: () => _showEditor(context, ref, c),
              );
            },
          ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          message: e.toString(),
          onRetry: () => ref.invalidate(categoriesProvider),
        ),
      ),
    );
  }

  Future<void> _showEditor(
    BuildContext context,
    WidgetRef ref,
    Category? existing,
  ) async {
    final ctrl = TextEditingController(text: existing?.name ?? '');
    final colors = <int>[
      0xFFEF5350, 0xFFEC407A, 0xFFAB47BC, 0xFF7E57C2,
      0xFF5C6BC0, 0xFF42A5F5, 0xFF26A69A, 0xFF66BB6A,
      0xFFFFA726, 0xFFFF7043, 0xFF8D6E63, 0xFF78909C,
    ];
    int selectedColor = existing?.color ?? colors.first;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) {
        return StatefulBuilder(builder: (ctx, setSheet) {
          return Padding(
            padding: EdgeInsets.only(
              left: 20,
              right: 20,
              top: 20,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  existing == null ? 'Tambah Kategori' : 'Edit Kategori',
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: ctrl,
                  autofocus: true,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Nama kategori',
                    prefixIcon: Icon(Icons.label_outline),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Warna',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: colors.map((c) {
                    final selected = c == selectedColor;
                    return GestureDetector(
                      onTap: () => setSheet(() => selectedColor = c),
                      child: Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Color(c),
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected
                                ? AppColors.textPrimary
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: selected
                            ? const Icon(Icons.check,
                                color: Colors.white, size: 18)
                            : null,
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 24),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(ctx).pop(false),
                        child: const Text('Batal'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton(
                        onPressed: () async {
                          final name = ctrl.text.trim();
                          if (name.isEmpty) return;
                          final repo =
                              ref.read(categoryRepositoryProvider);
                          if (existing == null) {
                            await repo.create(
                                name: name, color: selectedColor);
                          } else {
                            await repo.update(existing.copyWith(
                              name: name,
                              color: selectedColor,
                            ));
                          }
                          if (ctx.mounted) Navigator.of(ctx).pop(true);
                        },
                        child: const Text('Simpan'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          );
        });
      },
    );

    if (saved == true) {
      ref.invalidate(categoriesProvider);
    }
  }

  Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
    Category cat,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hapus kategori?'),
        content: Text(
          'Kategori "${cat.name}" akan dihapus. '
          'Produk yang menggunakan kategori ini akan jadi tanpa kategori.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final result = await ref.read(categoryRepositoryProvider).delete(cat.id);
    if (result is Err) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.failureOrNull!.message)),
        );
      }
      return;
    }
    ref.invalidate(categoriesProvider);
  }
}
