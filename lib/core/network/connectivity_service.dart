import 'dart:async';
import 'dart:io';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../constants/app_constants.dart';

final connectivityServiceProvider = Provider<ConnectivityService>((ref) {
  final service = ConnectivityService();
  ref.onDispose(service.dispose);
  return service;
});

final isOnlineProvider = StreamProvider<bool>((ref) {
  final service = ref.watch(connectivityServiceProvider);
  return service.onConnectivityChanged;
});

/// Confirms the backend host actually answers. Injectable so tests stay
/// deterministic and offline-safe.
typedef ReachabilityProbe = Future<bool> Function();

/// Tracks whether the app can reach the backend.
///
/// The OS radio is the primary signal, but it lies often enough to matter:
/// the iOS simulator and some captive-portal networks report `none` while
/// every API call succeeds. A "no network" report is therefore only believed
/// after the API host fails to answer, and any successful response flips the
/// state straight back online.
class ConnectivityService {
  ConnectivityService({Connectivity? connectivity, ReachabilityProbe? probe})
    : _connectivity = connectivity ?? Connectivity(),
      _probe = probe ?? _probeApi {
    _detectSimulator();
    _subscription = _connectivity.onConnectivityChanged.listen(_handleResults);
    // Initial check - defer to allow simulator detection to complete
    Future.delayed(const Duration(milliseconds: 100), () {
      _connectivity.checkConnectivity().then(_handleResults).catchError((_) {});
    });
  }

  Future<void> _detectSimulator() async {
    if (kIsWeb || !Platform.isIOS) return;
    try {
      final info = await DeviceInfoPlugin().iosInfo;
      _isSimulator = !info.isPhysicalDevice;
      if (_isSimulator && kDebugMode) {
        debugPrint('ConnectivityService: iOS simulator detected, forcing online');
        _setOnline(true);
      }
    } catch (_) {}
  }

  /// How long an answered API call keeps the app counted as online without
  /// asking the host again.
  static const apiGrace = Duration(seconds: 30);

  /// Re-check cadence while the radio insists there is no network but the
  /// host keeps answering.
  static const recheckEvery = Duration(seconds: 30);

  final Connectivity _connectivity;
  final ReachabilityProbe _probe;
  StreamSubscription<List<ConnectivityResult>>? _subscription;
  final _controller = StreamController<bool>.broadcast();

  bool _platformOnline = true;
  bool _isOnline = true;
  bool _probing = false;
  bool _isSimulator = false;
  DateTime? _lastApiReach;
  Timer? _recheck;

  bool get isOnline => _isOnline;

  Stream<bool> get onConnectivityChanged => _controller.stream;

  /// The backend just answered — the strongest signal there is. Wire this to
  /// the API client on every response; even an error status proves the host
  /// is reachable.
  void reportReachable() {
    _lastApiReach = DateTime.now();
    _setOnline(true);
    if (!_platformOnline) _scheduleRecheck();
  }

  void _handleResults(List<ConnectivityResult> results) {
    _platformOnline = results.any((r) => r != ConnectivityResult.none);
    unawaited(_evaluate());
  }

  Future<void> _evaluate() async {
    _recheck?.cancel();
    // iOS simulators often report ConnectivityResult.none even with internet.
    // Trust the API probe instead of the OS radio on simulators.
    if (_isSimulator) {
      if (_apiRecentlyReached) {
        _setOnline(true);
        _scheduleRecheck();
        return;
      }
      if (_probing) return;
      _probing = true;
      final reachable = await _probe();
      _probing = false;
      if (reachable) {
        _lastApiReach = DateTime.now();
        _setOnline(true);
        _scheduleRecheck();
      } else {
        _setOnline(false);
      }
      return;
    }
    if (_platformOnline) {
      _setOnline(true);
      return;
    }
    if (_apiRecentlyReached) {
      _setOnline(true);
      _scheduleRecheck();
      return;
    }
    if (_probing) return;
    _probing = true;
    final reachable = await _probe();
    _probing = false;
    if (reachable) {
      _lastApiReach = DateTime.now();
      _setOnline(true);
      _scheduleRecheck();
      return;
    }
    _setOnline(false);
  }

  bool get _apiRecentlyReached {
    final at = _lastApiReach;
    return at != null && DateTime.now().difference(at) < apiGrace;
  }

  void _scheduleRecheck() {
    _recheck?.cancel();
    _recheck = Timer(recheckEvery, () => unawaited(_evaluate()));
  }

  void _setOnline(bool online) {
    if (_isOnline == online) return;
    _isOnline = online;
    _controller.add(online);
  }

  void dispose() {
    _recheck?.cancel();
    _subscription?.cancel();
    _controller.close();
  }

  /// Any HTTP status means the host answered; only a transport failure means
  /// the device is really offline.
  static Future<bool> _probeApi() async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 4);
    try {
      final request = await client.getUrl(Uri.parse(AppConstants.apiBaseUrl));
      final response = await request.close().timeout(
        const Duration(seconds: 5),
      );
      await response.drain<void>();
      return true;
    } catch (_) {
      return false;
    } finally {
      client.close(force: true);
    }
  }
}
