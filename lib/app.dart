import 'dart:async';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'core/deep_links.dart';
import 'core/network/connectivity_service.dart';
import 'core/network/token_store.dart';
import 'core/notifications/push_notification_service.dart';
import 'core/offline/offline_identity.dart';
import 'core/offline/providers.dart';
import 'core/providers/theme_provider.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'core/update/widgets/app_update_gate.dart';
import 'features/auth/providers.dart';
import 'features/dashboard/providers.dart';
import 'features/history/providers.dart';
import 'features/recipient_choice/data/recipient_models.dart';
import 'features/recipient_choice/providers.dart';
import 'features/services/providers.dart';
import 'features/shop/providers.dart';

/// App-wide scroll behavior that gives both Android and iOS a smooth,
/// elastic, native feel (and allows mouse/trackpad drag in Chrome DevTools).
class LidapayScrollBehavior extends MaterialScrollBehavior {
  const LidapayScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics(
      decelerationRate: ScrollDecelerationRate.normal,
      parent: AlwaysScrollableScrollPhysics(),
    );
  }

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) {
    // BouncingScrollPhysics handles overscroll elastically; no glow overlay.
    return child;
  }
}

String _savedDataLabel(DateTime? fetchedAt) {
  if (fetchedAt == null) return '';
  final local = fetchedAt.toLocal();
  final now = DateTime.now();
  final sameDay =
      local.year == now.year &&
      local.month == now.month &&
      local.day == now.day;
  final format = sameDay ? DateFormat.jm() : DateFormat('MMM d, h:mm a');
  return ' as of ${format.format(local)}';
}

class LidapayApp extends ConsumerStatefulWidget {
  const LidapayApp({super.key});

  @override
  ConsumerState<LidapayApp> createState() => _LidapayAppState();
}

class _LidapayAppState extends ConsumerState<LidapayApp>
    with WidgetsBindingObserver {
  final GlobalKey<ScaffoldMessengerState> _messengerKey =
      GlobalKey<ScaffoldMessengerState>();
  PaymentDeepLinkHandler? _deepLinks;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _applyEdgeToEdge();
    final router = ref.read(routerProvider);

    // Initialize Push & Local Notifications with the GoRouter instance
    ref
        .read(pushNotificationServiceProvider)
        .initialize(
          router: router,
          hasSession: () => ref.read(hasSessionProvider),
        );

    // AppLinks streams `lidapay://` payment returns for the lifetime of the
    // app; URIs that arrive before a session exists are parked until
    // [hasSessionProvider] flips, then flushed once.
    _deepLinks = PaymentDeepLinkHandler(
      router: router,
      hasSession: () => ref.read(hasSessionProvider),
    );
    _deepLinks!.start();
    ref.listenManual(hasSessionProvider, (_, hasSession) {
      if (!hasSession) {
        ref.read(trackedPendingTopupsProvider.notifier).state = const {};
      }
      // Refresh/clear in-memory cart and orders whenever the signed-in account changes.
      ref.invalidate(cartProvider);
      ref.invalidate(ordersControllerProvider);
      _deepLinks?.flush();
      ref.read(pushNotificationServiceProvider).flushPendingNavigation(router);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _deepLinks?.dispose();
    super.dispose();
  }

  /// Returning from the ExpressPay browser, biometrics, or a permission
  /// dialog can re-inset the window on Samsung/Huawei devices — keep the
  /// app edge-to-edge like other modern apps. Also refresh the profile so
  /// verification flags (e.g. an email link opened in the browser) and
  /// other server-side state are current when the user comes back.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _applyEdgeToEdge();
      unawaited(ref.read(authSessionProvider.notifier).refreshProfile());
      if (ref.read(hasSessionProvider)) {
        unawaited(ref.read(pushNotificationServiceProvider).syncDeviceToken());
        unawaited(
          ref.read(pendingRecipientDecisionsProvider.notifier).refresh(),
        );
      }
    }
  }

  void _applyEdgeToEdge() {
    try {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    } catch (_) {
      // Platform channel not attached yet (early init) — harmless.
    }
  }

  /// A permanently rejected cart edit is dropped from the outbox, so the reason
  /// has to reach the customer or the change just vanishes. Read once, when
  /// the pending count settles, and shown by the cart screen until dismissed.
  Future<void> _surfaceCartSyncRejection() async {
    try {
      final message = await ref
          .read(offlineStoreProvider)
          .takeCartSyncError(offlineUserScope(ref.read(tokenStoreProvider)));
      if (message != null && mounted) {
        ref.read(cartSyncNoticeProvider.notifier).state = message;
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final router = ref.watch(routerProvider);
    final themeMode = ref.watch(themeModeProvider);
    final isOnline = ref.watch(isOnlineProvider).valueOrNull ?? true;
    final latestCacheFallbackAt = ref.watch(
      apiCacheFallbackPathsProvider.select((paths) {
        DateTime? latest;
        for (final fetchedAt in paths.values) {
          if (latest == null || fetchedAt.isAfter(latest)) latest = fetchedAt;
        }
        return latest;
      }),
    );
    final cacheFallbackActive = latestCacheFallbackAt != null;
    final hasSession = ref.watch(hasSessionProvider);
    ref.watch(shopOfflineSyncServiceProvider);
    if (hasSession) {
      // Keep background polling active across all tabs/screens while any
      // recipient decision is in flight.
      ref.watch(pendingRecipientTopupsProvider);
    }

    ref.listen<AsyncValue<int>>(pendingCartOperationsCountProvider, (
      previous,
      next,
    ) {
      final wasPending = (previous?.valueOrNull ?? 0) > 0;
      if (wasPending && (next.valueOrNull ?? 0) == 0) {
        ref.invalidate(cartProvider);
        unawaited(_surfaceCartSyncRejection());
      }
    });

    ref.listen<TopupOrderStatus?>(recentlySettledTopupProvider, (_, next) {
      if (next == null) return;
      ref.read(recentlySettledTopupProvider.notifier).state = null;
      ref.invalidate(walletSummaryProvider);
      ref.invalidate(lidaValueProvider);
      ref.invalidate(historyProvider);
      ref.invalidate(recentTransactionsProvider);

      // Avoid showing a duplicate snackbar when the sender is actively
      // looking at this exact top-up's terminal view on PendingTopupScreen.
      final activeId = ref.read(activeWaitingTopupOrderIdProvider);
      if (activeId == next.topupOrderId) return;

      final notice = describeSettledTopup(next);
      unawaited(
        ref
            .read(pushNotificationServiceProvider)
            .showLocalAlert(title: notice.title, body: notice.body),
      );
      _messengerKey.currentState?.showSnackBar(
        SnackBar(
          content: Text(notice.body),
          backgroundColor: notice.failed ? AppColors.error : null,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: notice.failed ? 6 : 5),
        ),
      );
    });

    final isDark =
        themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            MediaQuery.platformBrightnessOf(context) == Brightness.dark);

    // Dynamic System Navigation Bar & Status Bar overlay styling
    // Designed for Samsung One UI, Google Pixel, and standard Android navigation
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: isDark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: MaterialApp.router(
        scaffoldMessengerKey: _messengerKey,
        title: 'Lidapay',
        debugShowCheckedModeBanner: false,
        scrollBehavior: const LidapayScrollBehavior(),
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: themeMode,
        routerConfig: router,
        builder: (context, child) {
          // Automatic keyboard dismissal on outside tap (smooth redrawal)
          final content = AppUpdateGate(
            child: GestureDetector(
              behavior: HitTestBehavior.translucent,
              onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
              child: child ?? const SizedBox.shrink(),
            ),
          );

          final showSavedDataBanner = !isOnline || cacheFallbackActive;
          if (!showSavedDataBanner) return content;

          // Non-blocking offline/stale-data awareness banner
          return Column(
            children: [
              Expanded(child: content),
              Material(
                color: isOnline ? Colors.orange.shade900 : Colors.red.shade800,
                child: SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 6,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          isOnline
                              ? Icons.cloud_off_outlined
                              : Icons.wifi_off_rounded,
                          size: 16,
                          color: Colors.white,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isOnline
                                ? 'Live service unavailable — saved data${_savedDataLabel(latestCacheFallbackAt)} shown where possible.'
                                : 'Offline — saved data${_savedDataLabel(latestCacheFallbackAt)} shown where possible. Payments and live updates are unavailable.',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
