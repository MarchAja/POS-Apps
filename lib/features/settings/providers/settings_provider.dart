import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../../data/models/store.dart';

/// AsyncProvider untuk store profile saat ini.
///
/// Akan refetch otomatis saat di-`invalidate(storeProvider)`.
final storeProvider = FutureProvider<Store?>((ref) async {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.getStore();
});

/// Mode bisnis: 'retail' / 'resto' / 'hybrid'.
final businessModeProvider = FutureProvider<String>((ref) async {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.getBusinessMode();
});

/// Apakah app sedang berjalan dalam mode resto.
final isRestoModeProvider = FutureProvider<bool>((ref) async {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.isRestoMode();
});

/// Pajak default (%).
final taxPercentProvider = FutureProvider<double>((ref) async {
  final repo = ref.watch(settingsRepositoryProvider);
  return repo.getDouble('tax_percent');
});
