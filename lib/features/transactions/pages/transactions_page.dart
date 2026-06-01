import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../data/models/transaction.dart';
import '../../../shared/widgets/empty_state.dart';
import '../providers/transactions_provider.dart';
import 'transaction_detail_page.dart';

class TransactionsPage extends ConsumerStatefulWidget {
  const TransactionsPage({super.key});

  @override
  ConsumerState<TransactionsPage> createState() =>
      _TransactionsPageState();
}

class _TransactionsPageState extends ConsumerState<TransactionsPage> {
  Timer? _refreshTimer;
  static const _refreshInterval = Duration(seconds: 30);

  @override
  void initState() {
    super.initState();
    _refreshTimer =
        Timer.periodic(_refreshInterval, (_) => _refresh());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    ref.invalidate(transactionsProvider);
  }

  @override
  Widget build(BuildContext context) {
    final asyncList = ref.watch(transactionsProvider);
    final filter = ref.watch(txFilterProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh sekarang (auto tiap 30 detik)',
            onPressed: _refresh,
          ),
          PopupMenuButton<String>(
            icon: const Icon(Icons.filter_list),
            onSelected: (v) {
              final n = ref.read(txFilterProvider.notifier);
              switch (v) {
                case 'today':
                  n.today();
                case 'week':
                  n.week();
                case 'month':
                  n.month();
                case 'all':
                  n.all();
                case 'paid':
                  n.setStatus('paid');
                case 'open':
                  n.setStatus('open');
                case 'void':
                  n.setStatus('void');
                case 'all_status':
                  n.setStatus(null);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'today', child: Text('Hari ini')),
              PopupMenuItem(value: 'week', child: Text('7 Hari')),
              PopupMenuItem(value: 'month', child: Text('Bulan ini')),
              PopupMenuItem(value: 'all', child: Text('Semua tanggal')),
              PopupMenuDivider(),
              PopupMenuItem(value: 'paid', child: Text('Status: Lunas')),
              PopupMenuItem(value: 'open', child: Text('Status: Pending')),
              PopupMenuItem(value: 'void', child: Text('Status: Void')),
              PopupMenuItem(
                  value: 'all_status', child: Text('Semua status')),
            ],
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            padding: const EdgeInsets.symmetric(
                horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.success.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                  color: AppColors.success.withValues(alpha: 0.25)),
            ),
            child: const Row(
              children: [
                Icon(Icons.autorenew_rounded,
                    size: 14, color: AppColors.success),
                SizedBox(width: 6),
                Text(
                  'Auto-refresh tiap 30 detik',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.success,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Cari kode transaksi (TRX-...)',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (v) =>
                  ref.read(txFilterProvider.notifier).setQuery(v),
            ),
          ),
          _filterChips(filter, ref),
          Expanded(
            child: asyncList.when(
              data: (items) {
                if (items.isEmpty) {
                  return const EmptyState(
                    icon: Icons.receipt_long_outlined,
                    title: 'Belum ada transaksi',
                    message: 'Transaksi akan muncul di sini.',
                  );
                }
                return RefreshIndicator(
                  onRefresh: () async =>
                      ref.invalidate(transactionsProvider),
                  child: ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (_, i) => _TxTile(tx: items[i]),
                  ),
                );
              },
              loading: () =>
                  const Center(child: CircularProgressIndicator()),
              error: (e, _) => ErrorView(
                message: e.toString(),
                onRetry: () => ref.invalidate(transactionsProvider),
              ),
            ),
          ),
        ],
      ),
        ),
      ),
    );
  }

  Widget _filterChips(TxFilter filter, WidgetRef ref) {
    String rangeLabel() {
      if (filter.from == null) return 'Semua tanggal';
      return '${Formatters.dateShort(filter.from!)} → '
          '${Formatters.dateShort(filter.to!.subtract(const Duration(days: 1)))}';
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
      child: Wrap(
        spacing: 8,
        children: [
          Chip(
            avatar: const Icon(Icons.calendar_month, size: 16),
            label: Text(rangeLabel()),
            backgroundColor:
                AppColors.primary.withValues(alpha: 0.08),
            side: BorderSide.none,
          ),
          if (filter.status != null)
            Chip(
              label: Text('Status: ${filter.status}'),
              onDeleted: () =>
                  ref.read(txFilterProvider.notifier).setStatus(null),
              backgroundColor:
                  AppColors.primary.withValues(alpha: 0.08),
              side: BorderSide.none,
            ),
        ],
      ),
    );
  }
}

class _TxTile extends StatelessWidget {
  const _TxTile({required this.tx});
  final PosTransaction tx;

  @override
  Widget build(BuildContext context) {
    final (statusLabel, statusColor) = switch (tx.status) {
      TxStatus.paid => ('Lunas', AppColors.success),
      TxStatus.open => ('Pending', AppColors.warning),
      TxStatus.void_ => ('Void', AppColors.danger),
    };
    return ListTile(
      leading: CircleAvatar(
        backgroundColor: statusColor.withValues(alpha: 0.15),
        child: Icon(
          tx.status == TxStatus.paid
              ? Icons.check
              : tx.status == TxStatus.open
                  ? Icons.bookmark_outline
                  : Icons.close,
          color: statusColor,
          size: 20,
        ),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              tx.code,
              style: const TextStyle(fontWeight: FontWeight.w500),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Text(
            Formatters.currency(tx.total),
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: tx.status == TxStatus.void_
                  ? AppColors.danger
                  : AppColors.primary,
              decoration: tx.status == TxStatus.void_
                  ? TextDecoration.lineThrough
                  : null,
            ),
          ),
        ],
      ),
      subtitle: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(
          children: [
            Text(
              Formatters.dateTime(tx.createdAt),
              style: const TextStyle(fontSize: 11),
            ),
            const Spacer(),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                statusLabel,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: statusColor,
                ),
              ),
            ),
            if (tx.tableNo != null) ...[
              const SizedBox(width: 4),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                decoration: BoxDecoration(
                  color: AppColors.info.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  'Meja ${tx.tableNo}',
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: AppColors.info,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      onTap: () => Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => TransactionDetailPage(transactionId: tx.id),
        ),
      ),
    );
  }
}
