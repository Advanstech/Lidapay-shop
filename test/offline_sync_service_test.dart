import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidapay_app/core/network/connectivity_service.dart';
import 'package:lidapay_app/core/offline/offline_sync_service.dart';

class FakeConnectivity implements Connectivity {
  final _controller = StreamController<List<ConnectivityResult>>.broadcast();
  List<ConnectivityResult> current = [ConnectivityResult.wifi];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _controller.stream;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => current;

  void dispose() {
    _controller.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('failed synchronization retries with backoff until it succeeds', () async {
    final fakeConnectivity = FakeConnectivity();
    final connectivity = ConnectivityService(
      connectivity: fakeConnectivity,
      probe: () async => false,
    );
    addTearDown(connectivity.dispose);
    addTearDown(fakeConnectivity.dispose);

    var attempts = 0;
    final thirdAttempt = Completer<void>();
    final service = OfflineSyncService(
      connectivity: connectivity,
      initialRetryDelay: const Duration(milliseconds: 5),
      maximumRetryDelay: const Duration(milliseconds: 12),
      synchronize: () async {
        attempts++;
        if (attempts == 3 && !thirdAttempt.isCompleted) {
          thirdAttempt.complete();
        }
        return attempts >= 3;
      },
    )..start();
    addTearDown(service.dispose);

    await thirdAttempt.future.timeout(const Duration(milliseconds: 500));
    expect(attempts, 3);

    await Future<void>.delayed(const Duration(milliseconds: 25));
    expect(attempts, 3);
  });
}
