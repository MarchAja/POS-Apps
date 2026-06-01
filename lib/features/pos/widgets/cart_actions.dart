import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/error/result.dart';
import '../../../core/providers.dart';
import '../../../core/theme/app_colors.dart';
import '../../../data/repositories/transaction_repository.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/cart_provider.dart';
import '../providers/pending_orders_provider.dart';

Future<void> showCartTableDialog(
  BuildContext context,
  WidgetRef ref, {
  String title = 'Nama Meja',
  String hintText = 'Mis. Teras 1, VIP-2, Meja 5',
}) async {
  final cart = ref.read(cartProvider);
  final ctrl = TextEditingController(text: cart.tableNo ?? '');
  final result = await showDialog<String?>(
    context: context,
    builder: (dialogContext) {
      final viewInsets = MediaQuery.of(dialogContext).viewInsets;
      return Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
        child: AnimatedPadding(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: EdgeInsets.only(bottom: viewInsets.bottom),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    title,
                    style: Theme.of(dialogContext).textTheme.titleLarge,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: ctrl,
                    autofocus: true,
                    textInputAction: TextInputAction.done,
                    decoration: InputDecoration(
                      hintText: hintText,
                      prefixIcon: const Icon(Icons.table_restaurant),
                    ),
                    onSubmitted: (value) =>
                        Navigator.of(dialogContext).pop(value.trim()),
                  ),
                  const SizedBox(height: 20),
                  Wrap(
                    alignment: WrapAlignment.end,
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      if (cart.tableNo != null && cart.tableNo!.isNotEmpty)
                        TextButton(
                          onPressed: () => Navigator.of(dialogContext).pop(''),
                          child: const Text(
                            'Hapus',
                            style: TextStyle(color: AppColors.danger),
                          ),
                        ),
                      TextButton(
                        onPressed: () => Navigator.of(dialogContext).pop(null),
                        child: const Text('Batal'),
                      ),
                      FilledButton(
                        onPressed: () =>
                            Navigator.of(dialogContext).pop(ctrl.text.trim()),
                        child: const Text('Simpan'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
  if (result == null) return;
  ref.read(cartProvider.notifier).setTable(result.isEmpty ? null : result);
}

Future<void> holdCurrentCart(
  BuildContext context,
  WidgetRef ref, {
  bool popAfterSuccess = false,
}) async {
  final cart = ref.read(cartProvider);
  if (cart.isEmpty) return;

  final user = ref.read(currentUserProvider);
  if (user == null) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sesi pengguna tidak ditemukan.')),
    );
    return;
  }

  final draft = TransactionDraft(
    userId: user.id,
    customerId: cart.customerId,
    tableNo: cart.tableNo,
    items: cart.items,
    discountValue: cart.discountValue,
    discountType: cart.discountType,
    taxPercent: cart.taxPercent,
    payments: const [],
    note: cart.note,
  );

  final result =
      await ref.read(transactionRepositoryProvider).holdTransaction(draft);
  if (!context.mounted) return;

  switch (result) {
    case Err(failure: final failure):
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(failure.message)),
      );
    case Ok(value: final order):
      final messenger = ScaffoldMessenger.of(context);
      ref.read(cartProvider.notifier).clear();
      ref.invalidate(pendingOrdersProvider);
      if (popAfterSuccess && context.mounted) {
        Navigator.of(context).pop();
      }
      messenger.showSnackBar(
        SnackBar(
          content: Text('Pesanan ditahan (${order.code})'),
          backgroundColor: AppColors.success,
        ),
      );
  }
}
