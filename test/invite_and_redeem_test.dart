import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidapay_app/core/network/api_client.dart';
import 'package:lidapay_app/core/network/api_exception.dart';
import 'package:lidapay_app/core/network/token_store.dart';
import 'package:lidapay_app/features/services/data/remote_services_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Stub adapter that records requests and returns configurable responses.
class _StubAdapter implements HttpClientAdapter {
  _StubAdapter(this.respond, {this.status});

  final Object? Function(RequestOptions options) respond;
  final int Function(RequestOptions options)? status;
  final requests = <RequestOptions>[];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return ResponseBody.fromString(
      jsonEncode(respond(options)),
      status?.call(options) ?? 200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

Future<(ApiClient, _StubAdapter)> _client(
  Object? Function(RequestOptions options) respond, {
  int Function(RequestOptions options)? status,
}) async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final adapter = _StubAdapter(respond, status: status);
  final dio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = adapter;
  final refreshDio = Dio(BaseOptions(baseUrl: 'https://api.test'))
    ..httpClientAdapter = adapter;
  return (
    ApiClient(dio: dio, refreshDio: refreshDio, tokenStore: TokenStore(prefs)),
    adapter,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('InviteOverview resilience', () {
    test('survives when stats endpoint returns 500', () async {
      final (api, _) = await _client(
        (options) {
          if (options.path.contains('invitation-link/stats')) {
            return {'message': 'Internal server error'};
          }
          if (options.path.contains('users/points')) {
            return {'points': 150};
          }
          if (options.path.contains('invitation-link/generate')) {
            return {'invitationLink': 'https://lidapay.com/invite/abc123'};
          }
          return {};
        },
        status: (options) {
          if (options.path.contains('invitation-link/stats')) return 500;
          return 200;
        },
      );
      final overview = await RemoteServicesRepository(api).getInviteOverview();
      // Stats failed but points and generate succeeded.
      expect(overview.userPoints, 150);
      expect(overview.link, 'https://lidapay.com/invite/abc123');
      expect(overview.totalUsageCount, 0);
    });

    test('survives when points endpoint returns 500', () async {
      final (api, _) = await _client(
        (options) {
          if (options.path.contains('invitation-link/stats')) {
            return {
              'totalUsageCount': 5,
              'totalPointsEarned': 250,
              'invitationLinks': [
                {
                  'link': 'https://lidapay.com/invite/xyz',
                  'usageCount': 5,
                  'pointsEarned': 250,
                },
              ],
            };
          }
          if (options.path.contains('users/points')) {
            return {'message': 'Internal server error'};
          }
          return {};
        },
        status: (options) {
          if (options.path.contains('users/points')) return 500;
          return 200;
        },
      );
      final overview = await RemoteServicesRepository(api).getInviteOverview();
      // Points failed but stats succeeded.
      expect(overview.totalUsageCount, 5);
      expect(overview.totalPointsEarned, 250);
      expect(overview.link, 'https://lidapay.com/invite/xyz');
      expect(overview.userPoints, 0); // fallback
    });

    test('survives when all endpoints fail', () async {
      final (api, _) = await _client(
        (_) => {'message': 'Internal server error'},
        status: (_) => 500,
      );
      final overview = await RemoteServicesRepository(api).getInviteOverview();
      expect(overview.link, '');
      expect(overview.userPoints, 0);
      expect(overview.totalUsageCount, 0);
      expect(overview.links, isEmpty);
    });

    test('generates link when stats returns empty links', () async {
      final (api, adapter) = await _client((options) {
        if (options.path.contains('invitation-link/stats')) {
          return {'totalUsageCount': 0, 'invitationLinks': []};
        }
        if (options.path.contains('users/points')) {
          return {'points': 50};
        }
        if (options.path.contains('invitation-link/generate')) {
          return {'invitationLink': 'https://lidapay.com/invite/new'};
        }
        return {};
      });
      final overview = await RemoteServicesRepository(api).getInviteOverview();
      expect(overview.link, 'https://lidapay.com/invite/new');
      // Verify generate was called.
      expect(
        adapter.requests.any(
          (r) => r.path.contains('invitation-link/generate'),
        ),
        isTrue,
      );
    });
  });

  group('Points redeem resilience', () {
    test('getPointsRedeemOptions tries alternate path on 404', () async {
      final (api, adapter) = await _client(
        (options) {
          if (options.path.contains('lidapoints/redeem/options')) {
            return {'message': 'Not found'};
          }
          if (options.path.contains('lidapoint/redeem/options')) {
            return [
              {
                'optionId': 'airtime',
                'name': 'Airtime',
                'minPoints': 100,
                'needsDestination': true,
              },
            ];
          }
          return {};
        },
        status: (options) {
          if (options.path.contains('lidapoints/redeem/options')) return 404;
          return 200;
        },
      );
      final options = await RemoteServicesRepository(api)
          .getPointsRedeemOptions();
      expect(options.length, 1);
      expect(options.first.name, 'Airtime');
      // Both paths were tried.
      expect(adapter.requests.length, 2);
    });

    test('getPointsRedeemOptions tries alternate path on 500', () async {
      final (api, adapter) = await _client(
        (options) {
          if (options.path.contains('lidapoints/redeem/options')) {
            return {'message': 'Internal server error'};
          }
          if (options.path.contains('lidapoint/redeem/options')) {
            return [
              {'optionId': 'data', 'name': 'Data Bundle', 'minPoints': 200},
            ];
          }
          return {};
        },
        status: (options) {
          if (options.path.contains('lidapoints/redeem/options')) return 500;
          return 200;
        },
      );
      final options = await RemoteServicesRepository(api)
          .getPointsRedeemOptions();
      expect(options.length, 1);
      expect(options.first.name, 'Data Bundle');
    });

    test('getPointsRedeemQuote throws when all paths fail', () async {
      final (api, _) = await _client(
        (_) => {'message': 'Not found'},
        status: (_) => 404,
      );
      expect(
        () => RemoteServicesRepository(api).getPointsRedeemQuote(points: 100),
        throwsA(isA<ApiException>()),
      );
    });

    test('confirmPointsRedeem sends idempotency header', () async {
      final (api, adapter) = await _client(
        (options) {
          if (options.path.contains('lidapoint/redeem/confirm')) {
            return {
              'reference': 'LPR-123',
              'title': 'Points redeemed',
              'amount': 0,
            };
          }
          return {'message': 'Not found'};
        },
        status: (options) {
          if (options.path.contains('lidapoint/redeem/confirm')) return 200;
          return 404;
        },
      );
      await RemoteServicesRepository(api)
          .confirmPointsRedeem(quoteId: 'Q-1', idempotencyKey: 'LPR-test-key');
      final confirmRequest = adapter.requests.firstWhere(
        (r) => r.path.contains('redeem/confirm'),
      );
      expect(confirmRequest.headers['X-Idempotency-Key'], 'LPR-test-key');
    });
  });
}
