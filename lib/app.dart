import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/constants/app_constants.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'providers/app_providers.dart';
import 'services/notification_service.dart';

class MediTrackApp extends ConsumerStatefulWidget {
  const MediTrackApp({super.key});

  @override
  ConsumerState<MediTrackApp> createState() => _MediTrackAppState();
}

class _MediTrackAppState extends ConsumerState<MediTrackApp>
    with WidgetsBindingObserver {
  StreamSubscription<String?>? _tapSub;
  StreamSubscription<void>? _changeSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    _tapSub = NotificationService.instance.onNotificationTap.listen((route) {
      if (route != null && mounted) {
        ref.read(appRouterProvider).go(route);
      }
    });

    _changeSub = NotificationService.instance.onDataChanged.listen((_) {
      if (mounted) {
        ref.read(appActionsProvider).refreshFromExternalChange();
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pending = NotificationService.instance.pendingInitialRoute;
      if (pending != null) {
        NotificationService.instance.pendingInitialRoute = null;
        ref.read(appRouterProvider).go(pending);
      }
      // Keep scheduled reminders up to date on app launch.
      ref.read(appActionsProvider).syncNotifications();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // Refresh UI in case background notification actions modified SQLite.
      ref.read(appActionsProvider).refreshFromExternalChange();
      ref.invalidate(notificationPermissionProvider);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _tapSub?.cancel();
    _changeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(settingsProvider.select((s) => s.themeMode));
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: AppConstants.appName,
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      routerConfig: router,
    );
  }
}
