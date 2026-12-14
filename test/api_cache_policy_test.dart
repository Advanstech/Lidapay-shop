import 'package:flutter_test/flutter_test.dart';
import 'package:lidapay_app/core/network/api_cache_policy.dart';
import 'package:lidapay_app/core/network/api_endpoints.dart';

void main() {
  test(
    'cache policy covers catalogues, account reads, and excludes mutations',
    () {
      final products = ApiCachePolicy.forRequest(
        'GET',
        ApiEndpoints.shopProducts,
      );
      expect(products, isNotNull);
      expect(products!.shared, isTrue);

      final wallet = ApiCachePolicy.forRequest('GET', ApiEndpoints.wallet);
      expect(wallet, isNotNull);
      expect(wallet!.shared, isFalse);

      final history = ApiCachePolicy.forRequest(
        'GET',
        ApiEndpoints.userTransactions('user-1'),
      );
      expect(history, isNotNull);
      expect(history!.shared, isFalse);

      final notifications = ApiCachePolicy.forRequest(
        'GET',
        ApiEndpoints.notifications,
      );
      expect(notifications, isNotNull);
      expect(notifications!.shared, isFalse);

      final cataloguePost = ApiCachePolicy.forRequest(
        'POST',
        ApiEndpoints.internetBundlelist,
      );
      expect(cataloguePost, isNotNull);
      expect(cataloguePost!.shared, isTrue);

      expect(
        ApiCachePolicy.forRequest('GET', ApiEndpoints.reloadlyFxRate(265)),
        isNull,
      );
      expect(
        ApiCachePolicy.forRequest('POST', ApiEndpoints.airtimeTopup),
        isNull,
      );
      expect(
        ApiCachePolicy.forRequest('POST', ApiEndpoints.shopCheckout),
        isNull,
      );
      expect(
        ApiCachePolicy.forRequest('POST', ApiEndpoints.advansisInitiate),
        isNull,
      );
    },
  );
}
