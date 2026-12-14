import 'dart:async';
import 'dart:math';

import '../network/connectivity_service.dart';

class OfflineSyncService {
  OfflineSyncService({
    required ConnectivityService connectivity,
    required Future<bool> Function() synchronize,
    Duration initialRetryDelay = const Duration(seconds: 2),
    Duration maximumRetryDelay = const Duration(minutes: 2),
  }) : _connectivity = connectivity,
       _synchronize = synchronize,
       _initialRetryDelay = initialRetryDelay,
       _maximumRetryDelay = maximumRetryDelay;

  final ConnectivityService _connectivity;
  final Future<bool> Function() _synchronize;
  final Duration _initialRetryDelay;
  final Duration _maximumRetryDelay;

  StreamSubscription<bool>? _subscription;
  Timer? _retryTimer;
  bool _running = false;
  int _failedAttempts = 0;

  void start() {
    _subscription ??= _connectivity.onConnectivityChanged.listen((online) {
      if (online) {
        unawaited(syncNow());
      } else {
        _retryTimer?.cancel();
      }
    });
    if (_connectivity.isOnline) unawaited(syncNow());
  }

  Future<void> syncNow() async {
    if (_running || !_connectivity.isOnline) return;
    _running = true;
    var succeeded = false;
    try {
      succeeded = await _synchronize();
    } catch (_) {
      succeeded = false;
    } finally {
      _running = false;
    }
    if (succeeded) {
      _failedAttempts = 0;
      _retryTimer?.cancel();
    } else {
      _scheduleRetry();
    }
  }

  void _scheduleRetry() {
    if (!_connectivity.isOnline) return;
    _failedAttempts++;
    final multiplier = pow(2, _failedAttempts - 1).toInt();
    var milliseconds = _initialRetryDelay.inMilliseconds * multiplier;
    if (milliseconds > _maximumRetryDelay.inMilliseconds) {
      milliseconds = _maximumRetryDelay.inMilliseconds;
    }
    _retryTimer?.cancel();
    _retryTimer = Timer(Duration(milliseconds: milliseconds), () {
      unawaited(syncNow());
    });
  }

  void dispose() {
    _retryTimer?.cancel();
    _subscription?.cancel();
  }
}
