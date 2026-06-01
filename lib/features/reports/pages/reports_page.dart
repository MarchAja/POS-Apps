import 'dart:async';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../data/models/payment.dart';
import '../../../data/repositories/report_repository.dart';
import '../../categories/providers/categories_provider.dart';
import '../../settings/providers/settings_provider.dart';
import '../providers/reports_provider.dart';
import '../services/report_export_service.dart';

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  Timer? _refreshTimer;
  static const _refreshInterval = Duration(seconds: 30);

  @override
  void initState() {
    super.initState();
    _refreshTimer = Timer.periodic(_refreshInterval, (_) => _refresh());
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  void _refresh() {
    if (!mounted) return;
    ref.invalidate(reportSummaryProvider);
    ref.invalidate(reportDailySeriesProvider);
    ref.invalidate(reportTopProductsProvider);
    ref.invalidate(reportPaymentMethodsProvider);
  }

  Future<void> _export(String type, WidgetRef ref) async {
    final summary = ref.read(reportSummaryProvider).value;
    final top = ref.read(reportTopProductsProvider).value;
    final pm = ref.read(reportPaymentMethodsProvider).value;
    final range = ref.read(reportRangeProvider);
    final store = ref.read(storeProvider).value;

    if (summary == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Data belum siap, coba lagi.')),
        );
      }
      return;
    }

    try {
      if (type == 'csv') {
        await ReportExportService.exportCsv(
          summary: summary,
          topProducts: top ?? [],
          payments: pm ?? [],
          from: range.from,
          to: range.to,
        );
      } else {
        await ReportExportService.exportPdf(
          summary: summary,
          topProducts: top ?? [],
          payments: pm ?? [],
          from: range.from,
          to: range.to,
          storeName: store?.name,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal export: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final ref = this.ref;
    final asyncSummary = ref.watch(reportSummaryProvider);
    final asyncSeries = ref.watch(reportDailySeriesProvider);
    final asyncTop = ref.watch(reportTopProductsProvider);
    final asyncPM = ref.watch(reportPaymentMethodsProvider);
    final range = ref.watch(reportRangeProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Laporan'),
        actions: [
          PopupMenuButton<String>(
            icon: const Icon(Icons.file_download_outlined),
            tooltip: 'Export laporan',
            onSelected: (v) => _export(v, ref),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'csv', child: Text('Export CSV')),
              PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
            ],
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh sekarang (auto tiap 30 detik)',
            onPressed: _refresh,
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: Responsive.maxContentWidth(context),
          ),
          child: ListView(
            padding: EdgeInsets.all(Responsive.horizontalPadding(context)),
            children: [
              _autoRefreshBanner(),
              const SizedBox(height: 8),
              _rangeChips(ref, range),
              const SizedBox(height: 12),
              _categoryFilter(ref),
              const SizedBox(height: 16),
          asyncSummary.when(
            data: _summaryCards,
            loading: () => const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Text('Error: $e'),
          ),
          const SizedBox(height: 24),
          _sectionHeader('Grafik Penjualan'),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 16, 16, 8),
              child: SizedBox(
                height: 200,
                child: asyncSeries.when(
                  data: _chart,
                  loading: () =>
                      const Center(child: CircularProgressIndicator()),
                  error: (e, _) => Center(child: Text('Error: $e')),
                ),
              ),
            ),
          ),
          const SizedBox(height: 24),
          _sectionHeader('Produk Terlaris'),
          const SizedBox(height: 8),
          asyncTop.when(
            data: _topProducts,
            loading: () => const SizedBox(),
            error: (e, _) => Text('Error: $e'),
          ),
          const SizedBox(height: 24),
          _sectionHeader('Metode Pembayaran'),
          const SizedBox(height: 8),
          asyncPM.when(
            data: _paymentMethods,
            loading: () => const SizedBox(),
            error: (e, _) => Text('Error: $e'),
          ),
          const SizedBox(height: 32),
        ],
      ),
        ),
      ),
    );
  }

  Widget _autoRefreshBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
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
    );
  }

  Widget _rangeChips(WidgetRef ref, ReportRange current) {
    final today = ReportRange.today();
    final week = ReportRange.week();
    final month = ReportRange.month();
    bool same(ReportRange a, ReportRange b) =>
        a.from == b.from && a.to == b.to;
    return Wrap(
      spacing: 8,
      children: [
        ChoiceChip(
          label: const Text('Hari ini'),
          selected: same(current, today),
          onSelected: (_) =>
              ref.read(reportRangeProvider.notifier).setToday(),
        ),
        ChoiceChip(
          label: const Text('7 Hari'),
          selected: same(current, week),
          onSelected: (_) =>
              ref.read(reportRangeProvider.notifier).setWeek(),
        ),
        ChoiceChip(
          label: const Text('Bulan ini'),
          selected: same(current, month),
          onSelected: (_) =>
              ref.read(reportRangeProvider.notifier).setMonth(),
        ),
      ],
    );
  }

  Widget _categoryFilter(WidgetRef ref) {
    final asyncCategories = ref.watch(categoriesProvider);
    final selectedId = ref.watch(reportCategoryFilterProvider);

    return asyncCategories.when(
      data: (categories) {
        if (categories.isEmpty) return const SizedBox.shrink();
        return SizedBox(
          height: 36,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: FilterChip(
                  label: const Text('Semua'),
                  selected: selectedId == null,
                  onSelected: (_) => ref
                      .read(reportCategoryFilterProvider.notifier)
                      .set(null),
                ),
              ),
              ...categories.map((cat) => Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      avatar: cat.color != null
                          ? CircleAvatar(
                              backgroundColor: Color(cat.color!),
                              radius: 6,
                            )
                          : null,
                      label: Text(cat.name),
                      selected: selectedId == cat.id,
                      onSelected: (_) => ref
                          .read(reportCategoryFilterProvider.notifier)
                          .set(selectedId == cat.id ? null : cat.id),
                    ),
                  )),
            ],
          ),
        );
      },
      loading: () => const SizedBox.shrink(),
      error: (_, _) => const SizedBox.shrink(),
    );
  }

  Widget _summaryCards(SalesSummary s) {
    return Column(
      children: [
        _bigCard(
          title: 'Total Penjualan',
          value: Formatters.currency(s.totalRevenue),
          subtitle: '${s.transactionCount} transaksi',
          icon: Icons.payments,
          color: AppColors.primary,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _smallCard(
                title: 'Laba Kotor',
                value: Formatters.currency(s.grossProfit),
                icon: Icons.trending_up,
                color: AppColors.success,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _smallCard(
                title: 'Diskon',
                value: Formatters.currency(s.totalDiscount),
                icon: Icons.discount_outlined,
                color: AppColors.warning,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _smallCard(
                title: 'Item Terjual',
                value: Formatters.number(s.itemCount),
                icon: Icons.shopping_bag_outlined,
                color: AppColors.info,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _smallCard(
                title: 'Rata-rata Tx',
                value: Formatters.currency(s.avgTransaction),
                icon: Icons.bar_chart,
                color: AppColors.accent,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _bigCard({
    required String title,
    required String value,
    required String subtitle,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [color, color.withValues(alpha: 0.7)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: Colors.white, size: 24),
              const SizedBox(width: 8),
              Text(
                title,
                style:
                    const TextStyle(color: Colors.white70, fontSize: 13),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            subtitle,
            style: const TextStyle(color: Colors.white70, fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _smallCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(height: 10),
            Text(
              title,
              style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 2),
            Text(
              value,
              style:
                  const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionHeader(String title) {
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

  Widget _chart(List<SalesPoint> points) {
    if (points.isEmpty) {
      return const Center(
        child: Text('Belum ada data',
            style: TextStyle(color: AppColors.textSecondary)),
      );
    }
    final maxY = points.fold<double>(
      1,
      (m, p) => p.revenue.toDouble() > m ? p.revenue.toDouble() : m,
    );
    final spots = List.generate(
      points.length,
      (i) => FlSpot(i.toDouble(), points[i].revenue.toDouble()),
    );

    return LineChart(
      LineChartData(
        minY: 0,
        maxY: maxY * 1.2,
        gridData: FlGridData(
          drawVerticalLine: false,
          horizontalInterval: maxY / 4,
          getDrawingHorizontalLine: (_) => FlLine(
            color: AppColors.border,
            strokeWidth: 1,
            dashArray: const [4, 4],
          ),
        ),
        borderData: FlBorderData(show: false),
        titlesData: FlTitlesData(
          rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false)),
          topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false)),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 56,
              interval: maxY / 4,
              getTitlesWidget: (v, _) => Padding(
                padding: const EdgeInsets.only(right: 4),
                child: Text(
                  _shortNumber(v.round()),
                  style: const TextStyle(fontSize: 10),
                ),
              ),
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 24,
              interval: (points.length / 6).ceilToDouble().clamp(1, 100),
              getTitlesWidget: (v, _) {
                final i = v.toInt();
                if (i < 0 || i >= points.length) return const SizedBox();
                return Text(
                  Formatters.dateShort(points[i].bucket).substring(0, 5),
                  style: const TextStyle(fontSize: 9),
                );
              },
            ),
          ),
        ),
        lineBarsData: [
          LineChartBarData(
            spots: spots,
            isCurved: true,
            color: AppColors.primary,
            barWidth: 2.5,
            isStrokeCapRound: true,
            dotData: const FlDotData(show: false),
            belowBarData: BarAreaData(
              show: true,
              color: AppColors.primary.withValues(alpha: 0.15),
            ),
          ),
        ],
      ),
    );
  }

  String _shortNumber(int value) {
    if (value >= 1000000) {
      return '${(value / 1000000).toStringAsFixed(1)}jt';
    } else if (value >= 1000) {
      return '${(value / 1000).toStringAsFixed(0)}rb';
    }
    return value.toString();
  }

  Widget _topProducts(List<TopProduct> top) {
    if (top.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Text(
              'Belum ada produk terjual',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ),
      );
    }
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < top.length; i++) ...[
            ListTile(
              leading: CircleAvatar(
                radius: 14,
                backgroundColor: i < 3
                    ? AppColors.accent
                    : AppColors.primary.withValues(alpha: 0.15),
                child: Text(
                  '${i + 1}',
                  style: TextStyle(
                    color: i < 3 ? Colors.white : AppColors.primary,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                ),
              ),
              title: Text(top[i].productName,
                  style: const TextStyle(fontSize: 14)),
              subtitle: Text(
                '${Formatters.number(top[i].qty)} terjual',
                style: const TextStyle(fontSize: 11),
              ),
              trailing: Text(
                Formatters.currency(top[i].revenue),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            if (i < top.length - 1) const Divider(height: 1, indent: 60),
          ],
        ],
      ),
    );
  }

  Widget _paymentMethods(List<PaymentMethodSummary> list) {
    if (list.isEmpty) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Center(
            child: Text(
              'Belum ada pembayaran',
              style: TextStyle(color: AppColors.textSecondary),
            ),
          ),
        ),
      );
    }
    return Card(
      child: Column(
        children: [
          for (var i = 0; i < list.length; i++) ...[
            ListTile(
              leading: Icon(
                _methodIcon(list[i].method),
                color: AppColors.primary,
              ),
              title: Text(_methodLabel(list[i].method)),
              subtitle: Text(
                '${list[i].count} transaksi',
                style: const TextStyle(fontSize: 11),
              ),
              trailing: Text(
                Formatters.currency(list[i].total),
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
            if (i < list.length - 1) const Divider(height: 1, indent: 60),
          ],
        ],
      ),
    );
  }

  IconData _methodIcon(String s) =>
      switch (PaymentMethod.fromString(s)) {
        PaymentMethod.cash => Icons.payments_outlined,
        PaymentMethod.qris => Icons.qr_code,
        PaymentMethod.transfer => Icons.account_balance,
        PaymentMethod.card => Icons.credit_card,
      };

  String _methodLabel(String s) => PaymentMethod.fromString(s).label;
}
