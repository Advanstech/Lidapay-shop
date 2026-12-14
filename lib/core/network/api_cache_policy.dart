import 'api_endpoints.dart';

class ApiCachePolicy {
  const ApiCachePolicy({required this.shared, required this.freshFor});

  final bool shared;
  final Duration freshFor;

  static const _catalogueFreshness = Duration(hours: 24);
  static const _productFreshness = Duration(hours: 6);
  static const _accountFreshness = Duration(minutes: 10);
  static const _statusFreshness = Duration(minutes: 2);

  static const _sharedGetPaths = {
    ApiEndpoints.shopCategories,
    ApiEndpoints.shopProducts,
    ApiEndpoints.shopFeatured,
    ApiEndpoints.shopDeliveryRateCard,
    ApiEndpoints.reloadlyCountryList,
    ApiEndpoints.gtPayBanks,
    ApiEndpoints.appVersionPolicy,
  };

  static const _userGetPaths = {
    ApiEndpoints.profile,
    ApiEndpoints.wallet,
    ApiEndpoints.userAccount,
    ApiEndpoints.points,
    ApiEndpoints.transactions,
    ApiEndpoints.transactionsDateRange,
    ApiEndpoints.lidaValueBalance,
    ApiEndpoints.lidaValueBalanceFallback,
    ApiEndpoints.lidaValueHistory,
    ApiEndpoints.lidaValueEligibility,
    ApiEndpoints.lidapointsBalance,
    ApiEndpoints.lidapointsHistory,
    '/api/v1/lidapoints/redeem/options',
    '/api/v1/lidapoint/redeem/options',
    ApiEndpoints.affiliateSummary,
    ApiEndpoints.invitationLinkGenerate,
    ApiEndpoints.invitationLinkStats,
    ApiEndpoints.shopCart,
    ApiEndpoints.shopOrders,
    ApiEndpoints.notifications,
    ApiEndpoints.recipientDecisionsPending,
  };

  static const _readOnlyPostPaths = {
    ApiEndpoints.internetBundlelist,
    ApiEndpoints.reloadlyFindCountryByCode,
    ApiEndpoints.reloadlyOperatorsByCountry,
    ApiEndpoints.reloadlyNetworkOperators,
    ApiEndpoints.reloadlyDataOperators,
    ApiEndpoints.gtPayServices,
    ApiEndpoints.gtPayBanks,
  };

  static ApiCachePolicy? forRequest(String method, String path) {
    final normalized = method.toUpperCase();
    if (normalized == 'GET') {
      if (_sharedGetPaths.contains(path) ||
          path.startsWith('${ApiEndpoints.shopProducts}/')) {
        return const ApiCachePolicy(shared: true, freshFor: _productFreshness);
      }
      if (path.endsWith('/tracking') ||
          path.startsWith('/api/v1/topups/') ||
          path.startsWith('/api/v1/transaction-status/')) {
        return const ApiCachePolicy(shared: false, freshFor: _statusFreshness);
      }
      if (_userGetPaths.contains(path) ||
          path.startsWith('${ApiEndpoints.shopOrders}/') ||
          path.startsWith('/api/v1/transactions/user/') ||
          path.startsWith('/api/v1/transactions/stats/') ||
          path.startsWith('/api/v1/transactions/trans-id/') ||
          path.startsWith('/api/v1/transactions/trans-trxn/') ||
          path.startsWith('${ApiEndpoints.notifications}/') ||
          path.startsWith('/api/v1/recipient-decisions/')) {
        return const ApiCachePolicy(shared: false, freshFor: _accountFreshness);
      }
      return null;
    }
    if (normalized == 'POST' && _readOnlyPostPaths.contains(path)) {
      return const ApiCachePolicy(shared: true, freshFor: _catalogueFreshness);
    }
    return null;
  }
}
