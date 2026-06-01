import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../data/models/stock_movement.dart';
import '../../../shared/widgets/empty_state.dart';
import '../providers/stock_provider.dart';

/// Riwayat pergerakan stok seluruh produk (recent 100).
class StockHistoryPage extends ConsumerWidget {
  const StockHistoryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncMoves = ref.watch(recentStockMovementsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Riwayat Stok'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(recentStockMovementsProvider),
          ),
        ],
      ),
      body: asyncMoves.when(
        data: (moves) {
          if (moves.isEmpty) {
            return const EmptyState(
              icon: Icons.history,
              title: 'Belum ada pergerakan stok',
              message: 'Aktivitas stok masuk/keluar akan tercatat di sini.',
            );
          }
          return ListView.separated(
            itemCount: moves.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (_, i) => _MovementTile(move: moves[i]),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => ErrorView(message: e.toString()),
      ),
    );
  }
}

class _MovementTile extends StatelessWidget {
  const _MovementTile({required this.move});
  final StockMovement move;

  @override
  Widget build(BuildContext context) {
    final (icon, color, label) = switch (move.type) {
      StockMovementType.in_ => (Icons.arrow_downward, AppColors.success, 'Masuk'),
      StockMovementType.out =>
        (Icons.arrow_upward, AppColors.danger, 'Keluar'),
      StockMovementType.adjust =>
        (Icons.tune, AppColors.warning, 'Penyesuaian'),
    };

    return ListTile(
      leading: CircleAvatar(
        backgroundColor: color.withValues(alpha: 0.15),
        child: Icon(icon, color: color, size: 20),
      ),
      title: Row(
        children: [
          Expanded(
            child: Text(
              move.note ?? label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
          Text(
            '${move.type == StockMovementType.in_ ? '+' : move.type == StockMovementType.out ? '-' : ''}${Formatters.number(move.qty)}',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
      subtitle: Text(
        Formatters.dateTime(move.createdAt),
        style: const TextStyle(fontSize: 11),
      ),
    );
  }
}
