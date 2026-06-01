import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';

/// Provider untuk ThemeMode. Persisted ke settings DB.
final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);

class ThemeModeNotifier extends Notifier<ThemeMode> {
  static const _key = 'theme_mode';

  @override
  ThemeMode build() {
    _load();
    return ThemeMode.light;
  }

  Future<void> _load() async {
    final repo = ref.read(settingsRepositoryProvider);
    final value = await repo.get(_key);
    if (value == 'dark') {
      state = ThemeMode.dark;
    }
  }

  Future<void> setTheme(ThemeMode mode) async {
    state = mode;
    final repo = ref.read(settingsRepositoryProvider);
    await repo.set(_key, mode == ThemeMode.dark ? 'dark' : 'light');
  }
}
