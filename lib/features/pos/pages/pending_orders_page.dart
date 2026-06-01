import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/transaction.dart';
import '../../../shared/widgets/empty_state.dart';
import '../providers/cart_provider.dart';
import '../providers/pending_orders_provider.dart';

/// Daftar pesanan tertahan (open) — untuk mode resto/warung.
class PendingOrdersPage extends ConsumerWidget {
  const PendingOrdersPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncOrders = ref.watch(pendingOrdersProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pesanan Tertahan'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(pendingOrdersProvider),
          ),
        ],
      ),
      body: asyncOrders.when(
        data: (orders) {
          if (orders.isEmpty) {
            return const EmptyState(
              icon: Icons.bookmark_outline,
              title: 'Belum ada pesanan tertahan',
              message: 'Pesanan yang ditahan dari halaman keranjang '
                  'akan muncul di sini.',
            );
          }
          return ListView.separated(
            itemCount: orders.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) => _OrderTile(order: orders[i]),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(
          message: e.toString(),
          onRetry: () => ref.invalidate(pendingOrdersProvider),
        ),
      ),
    );
  }
}

class _OrderTile extends ConsumerWidget {
  const _OrderTile({required this.order});
  final PosTransaction order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: AppColors.warning.withValues(alpha: 0.15),
        child: const Icon(Icons.bookmark, color: AppColors.warning),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              order.tableNo != null
                  ? 'Meja ${order.tableNo}'
                  : order.code,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
          Text(
            Formatters.currency(order.total),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: AppColors.primary,
            ),
          ),
        ],
      ),
      subtitle: Text(
        '${order.code}  •  ${Formatters.dateTime(order.createdAt)}',
        style: const TextStyle(fontSize: 11),
      ),
      trailing: PopupMenuButton<String>(
        onSelected: (v) async {
          if (v == 'resume') {
            await _resume(context, ref);
          } else if (v == 'cancel') {
            await _cancel(context, ref);
          }
        },
        itemBuilder: (_) => const [
          PopupMenuItem(value: 'resume', child: Text('Lanjutkan / Bayar')),
          PopupMenuItem(
              value: 'cancel',
              child: Text('Batalkan',
                  style: TextStyle(color: AppColors.danger))),
        ],
      ),
      onTap: () => _resume(context, ref),
    );
  }

  Future<void> _resume(BuildContext context, WidgetRef ref) async {
    // Load detail
    final detail =
        await ref.read(transactionRepositoryProvider).getDetail(order.id);
    if (detail == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Detail tidak ditemukan')),
        );
      }
      return;
    }

    // Cek apakah cart sedang ada isinya
    final cart = ref.read(cartProvider);
    if (cart.isNotEmpty && context.mounted) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Keranjang aktif'),
          content: const Text(
              'Keranjang saat ini akan diganti dengan pesanan tertahan ini.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Batal'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Lanjutkan'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    // Load ke cart
    final notifier = ref.read(cartProvider.notifier);
    notifier.clear();
    notifier.setTable(order.tableNo);
    notifier.setDiscount(
      value: order.discountValue,
      type: order.discountType,
    );
    if (order.note != null) notifier.setNote(order.note);
    notifier.loadItems(detail.items);

    // Hapus tx pending dari DB (akan disimpan ulang saat checkout/hold)
    await ref
        .read(transactionRepositoryProvider)
        .deletePendingTransaction(order.id);
    ref.invalidate(pendingOrdersProvider);

    if (context.mounted) {
      Navigator.of(context).pop(); // back ke POS
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Pesanan ${order.code} dimuat ke keranjang'),
          backgroundColor: AppColors.success,
        ),
      );
    }
  }

  Future<void> _cancel(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Batalkan pesanan?'),
        content: Text(
          'Pesanan ${order.code} akan dihapus permanen.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Tidak'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Batalkan'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    final result = await ref
        .read(transactionRepositoryProvider)
        .deletePendingTransaction(order.id);
    if (result is Err && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(result.failureOrNull!.message)),
      );
      return;
    }
    ref.invalidate(pendingOrdersProvider);
  }
}
