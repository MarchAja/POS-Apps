import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/id_generator.dart';
import '../../../data/models/payment.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/quick_summary_provider.dart';
import 'receipt_page.dart';

/// Halaman pembayaran dengan dukungan split payment (gabungan beberapa
/// metode) dan catatan transaksi.
class PaymentPage extends ConsumerStatefulWidget {
  const PaymentPage({super.key});

  @override
  ConsumerState<PaymentPage> createState() => _PaymentPageState();
}

/// Entry untuk satu baris pembayaran dalam split payment.
class _PaymentLine {
  PaymentMethod method;
  int amount;
  String? refNo;

  _PaymentLine({
    this.method = PaymentMethod.cash,
    this.amount = 0,
    this.refNo,
  });
}

class _PaymentPageState extends ConsumerState<PaymentPage> {
  final List<_PaymentLine> _lines = [];
  final _noteCtrl = TextEditingController();
  bool _processing = false;

  @override
  void initState() {
    super.initState();
    final cart = ref.read(cartProvider);
    // Default: 1 line tunai dengan jumlah = total tagihan
    _lines.add(_PaymentLine(
      method: PaymentMethod.cash,
      amount: cart.total,
    ));
    // Pre-fill note dari cart kalau sudah pernah di-set
    _noteCtrl.text = cart.note ?? '';
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  int get _totalPaid => _lines.fold(0, (s, l) => s + l.amount);

  Future<void> _process() async {
    final cart = ref.read(cartProvider);
    final user = ref.read(currentUserProvider);
    if (user == null) {
      _err('Sesi login tidak valid');
      return;
    }
    if (cart.isEmpty) {
      _err('Keranjang kosong');
      return;
    }
    final validLines = _lines.where((l) => l.amount > 0).toList();
    if (validLines.isEmpty) {
      _err('Belum ada pembayaran yang diisi');
      return;
    }
    if (_totalPaid < cart.total) {
      _err('Pembayaran kurang Rp ${cart.total - _totalPaid}');
      return;
    }

    setState(() => _processing = true);

    final draft = TransactionDraft(
      userId: user.id,
      customerId: cart.customerId,
      tableNo: cart.tableNo,
      items: cart.items,
      discountValue: cart.discountValue,
      discountType: cart.discountType,
      taxPercent: cart.taxPercent,
      payments: validLines
          .map((l) => Payment(
                id: IdGenerator.uuid(),
                transactionId: '',
                method: l.method,
                amount: l.amount,
                refNo: (l.refNo == null || l.refNo!.trim().isEmpty)
                    ? null
                    : l.refNo!.trim(),
                paidAt: DateTime.now(),
              ))
          .toList(),
      note: _noteCtrl.text.trim().isEmpty ? null : _noteCtrl.text.trim(),
    );

    final result =
        await ref.read(transactionRepositoryProvider).checkout(draft);

    if (!mounted) return;
    setState(() => _processing = false);

    if (result is Err) {
      _err(result.failureOrNull!.message);
      return;
    }
    final tx = (result as Ok).value;
    ref.read(cartProvider.notifier).clear();
    // Invalidate caches biar dashboard banner & riwayat update instant.
    ref.invalidate(quickSummaryProvider);

    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => ReceiptPage(transactionId: tx.id),
      ),
    );
  }

  void _err(String m) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(m), backgroundColor: AppColors.danger),
    );
  }

  void _addLine() {
    final cart = ref.read(cartProvider);
    final remaining = cart.total - _totalPaid;
    setState(() {
      _lines.add(_PaymentLine(
        method: PaymentMethod.qris,
        amount: remaining > 0 ? remaining : 0,
      ));
    });
  }

  void _removeLine(int idx) {
    if (_lines.length <= 1) return;
    setState(() => _lines.removeAt(idx));
  }

  Future<void> _editLine(int idx) async {
    final updated = await showModalBottomSheet<_PaymentLine>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _PaymentLineEditor(
        initial: _lines[idx],
        suggestedAmount: ref.read(cartProvider).total - _totalPaid +
            _lines[idx].amount,
      ),
    );
    if (updated != null) {
      setState(() => _lines[idx] = updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cart = ref.watch(cartProvider);
    final total = cart.total;
    final paid = _totalPaid;
    final remaining = total - paid;
    final change = paid - total;

    return Scaffold(
      appBar: AppBar(title: const Text('Pembayaran')),
      body: SafeArea(
        child: Column(
          children: [
            // ─── Total banner ─────────────────────────────────
            Container(
              width: double.infinity,
              padding:
                  const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
              decoration: const BoxDecoration(
                gradient: AppColors.primaryGradient,
              ),
              child: Column(
                children: [
                  const Text(
                    'TOTAL TAGIHAN',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    Formatters.currency(total),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${cart.itemCount} item'
                    '${cart.tableNo != null ? '  •  Meja ${cart.tableNo}' : ''}',
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
            // ─── Body ─────────────────────────────────────────
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    children: [
                      const Icon(Icons.payments_outlined, size: 18),
                      const SizedBox(width: 8),
                      const Text(
                        'Metode Pembayaran',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const Spacer(),
                      Text(
                        '${_lines.length} metode',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  // Daftar baris pembayaran
                  for (var i = 0; i < _lines.length; i++)
                    _PaymentLineCard(
                      line: _lines[i],
                      canRemove: _lines.length > 1,
                      onTap: () => _editLine(i),
                      onRemove: () => _removeLine(i),
                    ),
                  const SizedBox(height: 4),
                  OutlinedButton.icon(
                    onPressed: _addLine,
                    icon: const Icon(Icons.add_rounded),
                    label: const Text('Tambah Metode Pembayaran'),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                    ),
                  ),
                  const SizedBox(height: 24),
                  // ─── Catatan transaksi ────────────────────
                  Row(
                    children: [
                      const Icon(Icons.note_alt_outlined, size: 18),
                      const SizedBox(width: 8),
                      const Text(
                        'Catatan',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(width: 6),
                      const Text(
                        '(opsional)',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _noteCtrl,
                    maxLines: 3,
                    minLines: 2,
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(
                      hintText: 'Mis. delivery via Gojek, customer A, dll',
                    ),
                  ),
                  const SizedBox(height: 24),
                  // ─── Summary ──────────────────────────────
                  _summary(total, paid, remaining, change),
                ],
              ),
            ),
            // ─── Bottom CTA ───────────────────────────────────
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.05),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: SafeArea(
                top: false,
                child: FilledButton(
                  onPressed:
                      (_processing || paid < total) ? null : _process,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size(double.infinity, 56),
                    backgroundColor: AppColors.primary,
                  ),
                  child: _processing
                      ? const SizedBox(
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation(Colors.white),
                          ),
                        )
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const Icon(Icons.check_circle_outline,
                                color: Colors.white, size: 20),
                            const SizedBox(width: 8),
                            Text(
                              paid < total
                                  ? 'Kurang ${Formatters.currency(total - paid)}'
                                  : 'Selesaikan Transaksi',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _summary(int total, int paid, int remaining, int change) {
    final isExact = paid == total;
    final isOver = paid > total;
    final isShort = paid < total;

    final Color statusColor;
    final String statusLabel;
    final String statusValue;
    final IconData statusIcon;

    if (isShort) {
      statusColor = AppColors.danger;
      statusLabel = 'Kurang';
      statusValue = Formatters.currency(remaining);
      statusIcon = Icons.error_outline;
    } else if (isOver) {
      statusColor = AppColors.success;
      statusLabel = 'Kembalian';
      statusValue = Formatters.currency(change);
      statusIcon = Icons.attach_money;
    } else {
      statusColor = AppColors.success;
      statusLabel = 'Pas';
      statusValue = '—';
      statusIcon = Icons.check_circle;
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _row('Total Tagihan', Formatters.currency(total)),
            const SizedBox(height: 6),
            _row('Total Bayar', Formatters.currency(paid)),
            const Divider(height: 20),
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: [
                  Icon(statusIcon, color: statusColor, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    statusLabel,
                    style: TextStyle(
                      color: statusColor,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  const Spacer(),
                  if (!isExact)
                    Text(
                      statusValue,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w800,
                        fontSize: 18,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String l, String v) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(l, style: const TextStyle(fontSize: 13)),
        Text(
          v,
          style:
              const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }
}

// ════════════════════════════════════════════════════════════════════════
// Payment Line Card — tile representing 1 payment in the list
// ════════════════════════════════════════════════════════════════════════

class _PaymentLineCard extends StatelessWidget {
  const _PaymentLineCard({
    required this.line,
    required this.canRemove,
    required this.onTap,
    required this.onRemove,
  });

  final _PaymentLine line;
  final bool canRemove;
  final VoidCallback onTap;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final method = line.method;
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppColors.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    _methodIcon(method),
                    color: AppColors.primary,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        method.label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                      if (line.refNo != null && line.refNo!.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'Ref: ${line.refNo}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 11,
                            ),
                          ),
                        )
                      else
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Text(
                            'Tap untuk edit',
                            style: TextStyle(
                              color: AppColors.textHint,
                              fontSize: 11,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  Formatters.currency(line.amount),
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: AppColors.primary,
                  ),
                ),
                if (canRemove) ...[
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(Icons.close_rounded,
                        size: 18, color: AppColors.danger),
                    onPressed: onRemove,
                    visualDensity: VisualDensity.compact,
                    tooltip: 'Hapus',
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  IconData _methodIcon(PaymentMethod m) => switch (m) {
        PaymentMethod.cash => Icons.payments_outlined,
        PaymentMethod.qris => Icons.qr_code,
        PaymentMethod.transfer => Icons.account_balance,
        PaymentMethod.card => Icons.credit_card,
      };
}

// ════════════════════════════════════════════════════════════════════════
// Payment Line Editor — bottom sheet untuk edit method + amount + ref
// ════════════════════════════════════════════════════════════════════════

class _PaymentLineEditor extends StatefulWidget {
  const _PaymentLineEditor({
    required this.initial,
    required this.suggestedAmount,
  });

  final _PaymentLine initial;
  final int suggestedAmount;

  @override
  State<_PaymentLineEditor> createState() => _PaymentLineEditorState();
}

class _PaymentLineEditorState extends State<_PaymentLineEditor> {
  late PaymentMethod _method;
  late TextEditingController _amountCtrl;
  late TextEditingController _refCtrl;

  @override
  void initState() {
    super.initState();
    _method = widget.initial.method;
    _amountCtrl = TextEditingController(
      text: widget.initial.amount > 0
          ? widget.initial.amount.toString()
          : '',
    );
    _refCtrl = TextEditingController(text: widget.initial.refNo ?? '');
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  int get _amount => int.tryParse(_amountCtrl.text) ?? 0;

  void _setAmount(int v) {
    setState(() => _amountCtrl.text = v.toString());
  }

  List<int> _suggestRoundedAmounts(int target) {
    if (target <= 0) return [];
    final out = <int>{};
    final denoms = [10000, 20000, 50000, 100000];
    for (final d in denoms) {
      final round = ((target + d - 1) ~/ d) * d;
      if (round != target) out.add(round);
    }
    final list = out.toList()..sort();
    return list.take(3).toList();
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.of(context).viewInsets.bottom;
    final suggestion = widget.suggestedAmount;
    final suggestions = _suggestRoundedAmounts(suggestion);

    return Padding(
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 20,
        bottom: viewInsets + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Text(
                  'Edit Pembayaran',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Metode',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: PaymentMethod.values.map((m) {
                final selected = _method == m;
                return ChoiceChip(
                  avatar: Icon(
                    _icon(m),
                    size: 16,
                    color: selected ? Colors.white : AppColors.textSecondary,
                  ),
                  label: Text(m.label),
                  selected: selected,
                  selectedColor: AppColors.primary,
                  labelStyle: TextStyle(
                    color: selected ? Colors.white : AppColors.textPrimary,
                    fontWeight: FontWeight.w500,
                  ),
                  onSelected: (_) => setState(() => _method = m),
                );
              }).toList(),
            ),
            const SizedBox(height: 18),
            const Text(
              'Nominal',
              style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _amountCtrl,
              autofocus: true,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style:
                  const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                prefixText: 'Rp ',
                prefixStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w500,
                ),
                helperText:
                    _amount > 0 ? Formatters.currency(_amount) : null,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 8),
            // Quick amount suggestions
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                if (suggestion > 0)
                  ActionChip(
                    label: Text('Sisa: ${Formatters.number(suggestion)}'),
                    onPressed: () => _setAmount(suggestion),
                  ),
                if (_method == PaymentMethod.cash)
                  ...suggestions.map((a) => ActionChip(
                        label: Text(Formatters.number(a)),
                        onPressed: () => _setAmount(a),
                      )),
              ],
            ),
            if (_method != PaymentMethod.cash) ...[
              const SizedBox(height: 18),
              const Text(
                'No. Referensi',
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _refCtrl,
                decoration: const InputDecoration(
                  hintText: 'Mis. RRN, no transfer (opsional)',
                  prefixIcon: Icon(Icons.tag),
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _amount <= 0
                  ? null
                  : () {
                      Navigator.of(context).pop(_PaymentLine(
                        method: _method,
                        amount: _amount,
                        refNo: _refCtrl.text.trim().isEmpty
                            ? null
                            : _refCtrl.text.trim(),
                      ));
                    },
              icon: const Icon(Icons.check),
              label: const Text('Simpan'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _icon(PaymentMethod m) => switch (m) {
        PaymentMethod.cash => Icons.payments_outlined,
        PaymentMethod.qris => Icons.qr_code,
        PaymentMethod.transfer => Icons.account_balance,
        PaymentMethod.card => Icons.credit_card,
      };
}
