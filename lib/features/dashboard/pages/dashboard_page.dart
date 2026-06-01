import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../data/repositories/report_repository.dart';
import '../providers/dashboard_providers.dart';

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padding = Responsive.horizontalPadding(context);
    final isWide = Responsive.isWide(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dashboard'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: () {
              ref.invalidate(dashboardSummaryProvider);
              ref.invalidate(dashboardTopProductsProvider);
              ref.invalidate(dashboardLowStockProvider);
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardSummaryProvider);
          ref.invalidate(dashboardTopProductsProvider);
          ref.invalidate(dashboardLowStockProvider);
          await Future.delayed(const Duration(milliseconds: 300));
        },
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: Responsive.maxContentWidth(context),
            ),
            child: ListView(
              padding: EdgeInsets.all(padding),
              children: [
                _greeting(),
                const SizedBox(height: 20),
                _todaySummary(ref, context),
                const SizedBox(height: 24),
                if (isWide)
                  _wideBottomSection(ref)
                else
                  _narrowBottomSection(ref),
                const SizedBox(height: 32),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Tablet: top products dan low stock side-by-side
  Widget _wideBottomSection(WidgetRef ref) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle('Produk Terlaris Hari Ini'),
              const SizedBox(height: 8),
              _topProducts(ref),
            ],
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionTitle('Stok Rendah'),
              const SizedBox(height: 8),
              _lowStock(ref),
            ],
          ),
        ),
      ],
    );
  }

  /// Phone: top products dan low stock stacked
  Widget _narrowBottomSection(WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Produk Terlaris Hari Ini'),
        const SizedBox(height: 8),
        _topProducts(ref),
        const SizedBox(height: 24),
        _sectionTitle('Stok Rendah'),
        const SizedBox(height: 8),
        _lowStock(ref),
      ],
    );
  }

  Widget _greeting() {
    final hour = DateTime.now().hour;
    final greeting = hour < 12
        ? 'Selamat Pagi'
        : hour < 17
            ? 'Selamat Siang'
            : 'Selamat Malam';
    return Text(
      '$greeting 👋',
      style: const TextStyle(
        fontSize: 22,
        fontWeight: FontWeight.w700,
        letterSpacing: -0.3,
      ),
    );
  }

  Widget _todaySummary(WidgetRef ref, BuildContext context) {
    final async = ref.watch(dashboardSummaryProvider);
    final isWide = Responsive.isWide(context);
    return async.when(
      data: (s) => Column(
        children: [
          _heroCard(s),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _statCard(
                  icon: Icons.receipt_long_rounded,
                  label: 'Transaksi',
                  value: '${s.transactionCount}',
                  color: AppColors.info,
                  large: isWide,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                  icon: Icons.shopping_bag_rounded,
                  label: 'Item Terjual',
                  value: Formatters.number(s.itemCount),
                  color: AppColors.accent,
                  large: isWide,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _statCard(
                  icon: Icons.trending_up_rounded,
                  label: 'Laba',
                  value: Formatters.currencyShort(s.grossProfit),
                  color: AppColors.success,
                  large: isWide,
                ),
              ),
            ],
          ),
        ],
      ),
      loading: () => const SizedBox(
        height: 140,
        child: Center(child: CircularProgressIndicator()),
      ),
      error: (e, _) => Text('Error: $e'),
    );
  }

  Widget _heroCard(SalesSummary s) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: const [
              Icon(Icons.payments_rounded, color: Colors.white70, size: 20),
              SizedBox(width: 8),
              Text(
                'Penjualan Hari Ini',
                style: TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            Formatters.currency(s.totalRevenue),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 28,
              fontWeight: FontWeight.bold,
              letterSpacing: -0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _statCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    bool large = false,
  }) {
    return Container(
      padding: EdgeInsets.all(large ? 16 : 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Icon(icon, size: large ? 24 : 20, color: color),
          SizedBox(height: large ? 8 : 6),
          Text(
            value,
            style: TextStyle(
              fontSize: large ? 18 : 15,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: large ? 12 : 10,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Text(
      title.toUpperCase(),
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        color: AppColors.textSecondary,
        letterSpacing: 0.5,
      ),
    );
  }

  Widget _topProducts(WidgetRef ref) {
    final async = ref.watch(dashboardTopProductsProvider);
    return async.when(
      data: (list) {
        if (list.isEmpty) {
          return _emptyCard('Belum ada penjualan hari ini');
        }
        return Card(
          child: Column(
            children: [
              for (var i = 0; i < list.length; i++) ...[
                ListTile(
                  dense: true,
                  leading: CircleAvatar(
                    radius: 14,
                    backgroundColor: i < 3
                        ? AppColors.accent.withValues(alpha: 0.15)
                        : AppColors.surfaceVariant,
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: i < 3 ? AppColors.accent : AppColors.textSecondary,
                      ),
                    ),
                  ),
                  title: Text(
                    list[i].productName,
                    style: const TextStyle(fontSize: 13),
                  ),
                  subtitle: Text(
                    '${Formatters.number(list[i].qty)} terjual',
                    style: const TextStyle(fontSize: 11),
                  ),
                  trailing: Text(
                    Formatters.currency(list[i].revenue),
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 12,
                    ),
                  ),
                ),
                if (i < list.length - 1)
                  const Divider(height: 1, indent: 56),
              ],
            ],
          ),
        );
      },
      loading: () => const SizedBox(height: 60),
      error: (e, _) => Text('Error: $e'),
    );
  }

  Widget _lowStock(WidgetRef ref) {
    final async = ref.watch(dashboardLowStockProvider);
    return async.when(
      data: (products) {
        if (products.isEmpty) {
          return _emptyCard('Semua stok aman 👍');
        }
        return Card(
          child: Column(
            children: [
              for (var i = 0; i < products.length; i++) ...[
                ListTile(
                  dense: true,
                  leading: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: products[i].isOutOfStock
                          ? AppColors.danger.withValues(alpha: 0.12)
                          : AppColors.warning.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Icon(
                      products[i].isOutOfStock
                          ? Icons.error_outline_rounded
                          : Icons.warning_amber_rounded,
                      size: 16,
                      color: products[i].isOutOfStock
                          ? AppColors.danger
                          : AppColors.warning,
                    ),
                  ),
                  title: Text(
                    products[i].name,
                    style: const TextStyle(fontSize: 13),
                  ),
                  trailing: Text(
                    'Sisa: ${Formatters.number(products[i].stock)}',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: products[i].isOutOfStock
                          ? AppColors.danger
                          : AppColors.warning,
                    ),
                  ),
                ),
                if (i < products.length - 1)
                  const Divider(height: 1, indent: 56),
              ],
            ],
          ),
        );
      },
      loading: () => const SizedBox(height: 60),
      error: (e, _) => Text('Error: $e'),
    );
  }

  Widget _emptyCard(String message) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: Text(
            message,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
