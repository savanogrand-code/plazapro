import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/theme/app_theme.dart';
import 'core/theme/theme_provider.dart';
import 'core/router/app_router.dart';
import 'core/providers/notification_provider.dart';
import 'core/services/notification_service.dart';

final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// Plaza Root Application Widget
class PlazaApp extends ConsumerWidget {
  const PlazaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themeMode = ref.watch(themeModeProvider);
    final router = ref.watch(routerProvider);

    // Initialize notification listeners (In-App Supabase Realtime + Native FCM Push)
    ref.watch(notificationServiceProvider);
    ref.watch(fcmNotificationServiceProvider);

    return MaterialApp.router(
      title: 'Plaza',
      scaffoldMessengerKey: scaffoldMessengerKey,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
