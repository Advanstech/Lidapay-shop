import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'core/device/device_identity.dart';
import 'core/network/token_store.dart';
import 'core/offline/offline_database.dart';
import 'core/offline/offline_database_opener.dart';
import 'core/offline/offline_security.dart';
import 'core/offline/providers.dart';
import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/providers.dart';
import 'features/payments/providers.dart';

void main() {
  runZonedGuarded<Future<void>>(
    () async {
      WidgetsFlutterBinding.ensureInitialized();

      // Configure Edge-to-Edge display on Android 10+ and Samsung One UI
      await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

      // Release builds must not write diagnostics (URLs, identifiers) to the
      // device log; release crash reporting is the field channel.
      if (!kDebugMode) {
        debugPrint = (String? message, {int? wrapWidth}) {};
      }

      // Global Framework Error Handler (prevents crashes from layout bugs)
      FlutterError.onError = (FlutterErrorDetails details) {
        FlutterError.presentError(details);
        debugPrint(
          'LidaPay Caught FlutterError: ${details.exceptionAsString()}',
        );
      };

      // Platform Dispatched Root Error Handler
      PlatformDispatcher.instance.onError = (Object error, StackTrace stack) {
        debugPrint('LidaPay Caught Platform Error: $error');
        return true; // Handled; avoid crashing host process
      };

      ProviderContainer? appContainer;

      // Graceful Error Widget Builder (anti-red screen of death in production)
      ErrorWidget.builder = (FlutterErrorDetails details) {
        // This widget can be built above MaterialApp (where a failed root build
        // is replaced), so it must bring its own Directionality — without it the
        // fallback itself throws "No Directionality widget found".
        return Directionality(
          textDirection: TextDirection.ltr,
          child: Material(
            color: AppColors.darkScaffold,
            child: SafeArea(
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.shield_outlined,
                        color: AppColors.primary,
                        size: 48,
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'LidaPay',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'An unexpected display issue occurred. Your data is safe.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: Colors.white70, fontSize: 14),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          try {
                            appContainer
                                ?.read(routerProvider)
                                .go(AppRoutes.home);
                            WidgetsBinding.instance.reassembleApplication();
                          } catch (_) {}
                        },
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Refresh Screen'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      };

      final prefs = await SharedPreferences.getInstance();

      // Load device identity (stable UUID, platform, manufacturer, app version)
      final identity = await DeviceIdentityLoader.load(prefs);

      // Initialize Keystore/Keychain secure secret store and migrate any legacy prefs
      final secrets = SecureSecretStore();
      final tokenStore = TokenStore(prefs, secrets: secrets);
      try {
        await tokenStore.load();
      } catch (e) {
        debugPrint('Token store load non-fatal warning: $e');
      }

      OfflineDatabase? offlineDatabase;
      try {
        final offlineKey = await OfflineDatabaseSecurity.loadOrCreateKey(
          secrets,
        );
        offlineDatabase = await openOfflineDatabaseWithRecovery(offlineKey)
            .timeout(const Duration(seconds: 4));
      } catch (e) {
        debugPrint('Offline database initialization warning: $e');
      }
      offlineDatabase ??= OfflineDatabase.memory();

      final container = ProviderContainer(
        overrides: [
          sharedPrefsProvider.overrideWithValue(prefs),
          tokenStoreProvider.overrideWithValue(tokenStore),
          secretStoreProvider.overrideWithValue(secrets),
          deviceIdentityProvider.overrideWithValue(identity),
          offlineDatabaseProvider.overrideWithValue(offlineDatabase),
        ],
      );
      appContainer = container;
      tokenStore.onCleared.listen((_) async {
        container.read(apiCacheFallbackPathsProvider.notifier).state = const {};
        try {
          await container.read(offlineStoreProvider).clearUserScopedData();
        } catch (_) {}
      });

      // Bring the encrypted fields of any in-flight purchase into memory before
      // the payment session can be constructed.
      try {
        await container
            .read(pendingPaymentStoreProvider)
            .hydrate()
            .timeout(const Duration(seconds: 2));
      } catch (e) {
        debugPrint('Pending payment hydrate warning: $e');
      }

      // Fast-boot with bounded timeout: prevent splash freeze if network/keystore is slow
      try {
        await container
            .read(authSessionProvider.notifier)
            .restore()
            .timeout(const Duration(seconds: 4));
      } catch (e) {
        debugPrint('Startup session restore timed out or failed: $e');
      }

      runApp(
        UncontrolledProviderScope(
          container: container,
          child: const LidapayApp(),
        ),
      );
    },
    (error, stackTrace) {
      debugPrint(
        'LidaPay runZonedGuarded caught unhandled error: $error\n$stackTrace',
      );
    },
  );
}
