import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidapay_app/core/network/connectivity_service.dart';

class FakeConnectivity implements Connectivity {
  final _controller = StreamController<List<ConnectivityResult>>.broadcast();
  List<ConnectivityResult> current = [ConnectivityResult.wifi];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      _controller.stream;

  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => current;

  void emit(List<ConnectivityResult> results) {
    current = results;
    _controller.add(results);
  }

  void dispose() {
    _controller.close();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ConnectivityService', () {
    late FakeConnectivity fakeConnectivity;

    ConnectivityService build({bool hostAnswers = false}) =>
        ConnectivityService(
          connectivity: fakeConnectivity,
          // Never touch the network from a test: the probe result is the input.
          probe: () async => hostAnswers,
        );

    setUp(() {
      fakeConnectivity = FakeConnectivity();
    });

    tearDown(() {
      fakeConnectivity.dispose();
    });

    test(
      'initial state defaults to online and updates from checkConnectivity',
      () async {
        final service = build();
        addTearDown(service.dispose);

        expect(service.isOnline, isTrue);
        await pumpEventQueue();
        expect(service.isOnline, isTrue);
      },
    );

    test(
      'transitions to offline when the radio drops and the host is unreachable',
      () async {
        final service = build();
        addTearDown(service.dispose);
        final events = <bool>[];
        final sub = service.onConnectivityChanged.listen(events.add);

        fakeConnectivity.emit([ConnectivityResult.none]);
        await pumpEventQueue();

        expect(service.isOnline, isFalse);
        expect(events, [false]);

        // Going back online
        fakeConnectivity.emit([ConnectivityResult.mobile]);
        await pumpEventQueue();

        expect(service.isOnline, isTrue);
        expect(events, [false, true]);

        // Emitting same state does not fire redundant duplicate event
        fakeConnectivity.emit([ConnectivityResult.wifi]);
        await pumpEventQueue();

        expect(events, [false, true]); // Still 2 events

        await sub.cancel();
      },
    );

    test(
      'keeps the app online when the radio lies but the host answers',
      () async {
        final service = build(hostAnswers: true);
        addTearDown(service.dispose);
        final events = <bool>[];
        final sub = service.onConnectivityChanged.listen(events.add);

        // The simulator's radio reports none while every request succeeds.
        fakeConnectivity.emit([ConnectivityResult.none]);
        await pumpEventQueue();

        expect(service.isOnline, isTrue);
        expect(events, isEmpty);

        await sub.cancel();
      },
    );

    test('an answered API call clears a false offline report', () async {
      final service = build();
      addTearDown(service.dispose);
      final events = <bool>[];
      final sub = service.onConnectivityChanged.listen(events.add);

      fakeConnectivity.emit([ConnectivityResult.none]);
      await pumpEventQueue();
      expect(service.isOnline, isFalse);

      service.reportReachable();
      await pumpEventQueue();
      expect(service.isOnline, isTrue);
      expect(events, [false, true]);

      await sub.cancel();
    });
  });
}
