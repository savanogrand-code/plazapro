import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/router/admin_router.dart';

final adminScaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Plaza Admin Root Application Widget (Dedicated for admin.plazapro.shop)
class PlazaAdminApp extends ConsumerWidget {
  const PlazaAdminApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(adminRouterProvider);

    return MaterialApp.router(
      title: 'Plaza Admin Command Center',
      scaffoldMessengerKey: adminScaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
