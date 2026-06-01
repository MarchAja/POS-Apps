import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/utils/responsive.dart';
import 'features/settings/providers/theme_provider.dart';

/// Root widget aplikasi.
class KasirKiroApp extends ConsumerWidget {
  const KasirKiroApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: appRouter,
      // Locale Indonesia
      locale: const Locale('id', 'ID'),
      supportedLocales: const [
        Locale('id', 'ID'),
        Locale('en', 'US'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      // Responsive text scaling — otomatis perbesar font di tablet
      // supaya tidak terasa terlalu kecil.
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final scale = Responsive.textScale(context);
        // Hormati scale system user, lalu kalikan dengan device scale.
        // Clamp supaya tidak ekstrim (mis. user set system scale 200%).
        final combined = (mq.textScaler.scale(scale)).clamp(1.0, 1.5);
        return MediaQuery(
          data: mq.copyWith(
            textScaler: TextScaler.linear(combined),
          ),
          child: child!,
        );
      },
    );
  }
}
