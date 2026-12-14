import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/network/connectivity_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/feedback_views.dart';
import '../../../core/widgets/product_image.dart';
import '../../../core/widgets/skeleton.dart';
import '../../auth/providers.dart';
import '../../payments/data/payment_models.dart';
import '../../payments/data/pending_payment.dart';
import '../../payments/providers.dart';
import '../../payments/widgets/payment_method_selector.dart';
import '../../payments/widgets/payment_status_sheet.dart';
import '../data/shop_models.dart';
import '../providers.dart';
import 'live_delivery_map_screen.dart';

/// True while an order still needs money. The backend settles the order's
/// `paymentStatus` (`pending` → `success`) through the provider callback, so
/// only a still-pending order with an unsettled payment offers a retry.
bool _needsPayment(ShopOrder order) =>
    order.status.toLowerCase() == 'pending' &&
    !const {'paid', 'success'}.contains(order.paymentStatus.toLowerCase());

/// Order rows carry the ISO code (`GHS`); every wallet screen in the app shows
/// the cedi sign, so receipts and the checkout sheet must agree.
String _amount(String currency, double value) =>
    Formatters.money(value, currency);

void _openOrderDetailSheet(
  BuildContext context,
  ShopOrder order, {
  VoidCallback? onClosed,
}) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    // The body scrolls, so the route's own drag never wins the gesture arena —
    // the sheet below owns the pull-down instead.
    enableDrag: false,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.9,
      minChildSize: 0.45,
      maxChildSize: 0.9,
      snap: true,
      shouldCloseOnMinExtent: true,
      builder: (context, scrollController) =>
          _OrderDetailSheet(order: order, scrollController: scrollController),
    ),
  ).whenComplete(() => onClosed?.call());
}

/// Restarts the checkout for an order that was created but never paid —
/// checkout clears the cart, so My Orders is the only way back to the payment
/// for it. The amount is the order total the server already priced. After the
/// method sheet the customer lands in the live status sheet: prompt sent,
/// waiting for the PIN, then a receipt or a retry — never a silent return.
Future<void> _payPendingOrder(
  BuildContext context,
  WidgetRef ref,
  ShopOrder order, {
  PaymentMethod initialMethod = PaymentMethod.mobileMoney,
}) async {
  if (!ref.read(connectivityServiceProvider).isOnline) {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Payments require an internet connection.')),
    );
    return;
  }
  final user = ref.read(authSessionProvider)?.user;
  final amountLabel = _amount(order.currency, order.total);
  final summary =
      'Order ${order.reference} · ${order.itemCount} '
      '${order.itemCount == 1 ? 'item' : 'items'}';
  final choice = await showPaymentMethodSheet(
    context: context,
    amountLabel: amountLabel,
    orderSummary: summary,
    registeredNumber: user?.contactPhone ?? '',
    showMobileMoney: true,
    initialMethod: initialMethod,
  );
  if (choice == null || !context.mounted) return;

  final notifier = ref.read(paymentSessionProvider.notifier);
  final outcome = await showPaymentStatusSheet(
    context: context,
    amountLabel: amountLabel,
    orderNumber: order.reference,
    orderSummary: summary,
    initialMethod: choice.method,
    start: () => notifier.beginPayment(
      PendingPayment.shopOrder(
        reference: newPaymentReference(),
        clientReference: newClientReference(),
        orderId: order.id,
        orderNumber: order.reference,
        total: order.total,
        currency: order.currency,
      ),
      method: choice.method,
      momoNumber: choice.momoNumber,
    ),
  );
  if (!context.mounted) return;

  final phase = ref.read(paymentSessionProvider).phase;
  if (phase == PaymentPhase.completed) {
    notifier.reset();
    ref.invalidate(userOrdersProvider);
    ref.invalidate(ordersControllerProvider);
    if (outcome == PaymentFlowOutcome.viewOrder) {
      // The sheet behind still holds the unpaid snapshot — close it so the
      // refreshed list (paid, with tracking) is back in front.
      Navigator.of(context).pop();
    }
    return;
  }
  if (outcome == PaymentFlowOutcome.tryCard) {
    await _payPendingOrder(
      context,
      ref,
      order,
      initialMethod: PaymentMethod.card,
    );
  }
}

/// The customer's confirmed drop-off pin, when the tracking payload carries
/// both coordinates (the backend includes them on `shippingAddress`).
DriverLocation? _dropOffPin(ShopOrderTracking tracking) {
  final address = tracking.shippingAddress;
  if (address == null || !address.hasDeliveryPin) return null;
  return DriverLocation(
    latitude: address.latitude!,
    longitude: address.longitude!,
  );
}

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key, this.initialOrderId});

  final String? initialOrderId;

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen>
    with WidgetsBindingObserver {
  bool _didOpenInitialOrder = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    // Reopening the orders screen must not show courier statuses that went
    // stale while another screen was in front — courier progress has no
    // push channel. The provider survives between visits, so refresh quietly
    // once it already holds rows.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (ref.read(ordersControllerProvider).hasValue) {
        ref.read(ordersControllerProvider.notifier).refresh();
      }
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(ordersControllerProvider.notifier).refresh();
    }
  }

  void _refreshOrders() =>
      ref.read(ordersControllerProvider.notifier).refresh();

  void _maybeOpenInitialOrder(List<ShopOrder>? orders) {
    final targetId = widget.initialOrderId?.trim();
    if (targetId == null ||
        targetId.isEmpty ||
        _didOpenInitialOrder ||
        orders == null) {
      return;
    }
    ShopOrder? matchedOrder;
    for (final order in orders) {
      if (order.id == targetId || order.reference == targetId) {
        matchedOrder = order;
        break;
      }
    }
    if (matchedOrder == null) return;
    _didOpenInitialOrder = true;
    final selected = matchedOrder;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _openOrderDetailSheet(context, selected, onClosed: _refreshOrders);
    });
  }

  @override
  Widget build(BuildContext context) {
    final ordersAsync = ref.watch(ordersControllerProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final state = ordersAsync.valueOrNull;
    final orders = state?.items;
    _maybeOpenInitialOrder(orders);

    final inTransit =
        orders
            ?.where(
              (o) => const {
                'shipped',
                'out_for_delivery',
                'processing',
                'paid',
              }.contains(o.status.toLowerCase()),
            )
            .length ??
        0;

    return Scaffold(
      backgroundColor: isDark ? AppColors.darkScaffold : null,
      body: RefreshIndicator(
        onRefresh: () => ref.read(ordersControllerProvider.notifier).load(),
        edgeOffset: MediaQuery.paddingOf(context).top + 110,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: _OrdersHero(
                count: orders?.length ?? 0,
                inTransit: inTransit,
                onRefresh: () =>
                    ref.read(ordersControllerProvider.notifier).load(),
              ),
            ),
            switch ((ordersAsync.isLoading, ordersAsync.hasError, state)) {
              (true, _, _) => SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: const [
                      AppSkeleton(height: 110, borderRadius: 22),
                      SizedBox(height: 12),
                      AppSkeleton(height: 110, borderRadius: 22),
                      SizedBox(height: 12),
                      AppSkeleton(height: 110, borderRadius: 22),
                    ],
                  ),
                ),
              ),
              (false, true, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: ErrorView(
                  message: 'Could not load your orders.',
                  onRetry: () =>
                      ref.read(ordersControllerProvider.notifier).load(),
                ),
              ),
              (false, false, final OrdersListState s) when s.items.isEmpty =>
                SliverFillRemaining(
                  hasScrollBody: false,
                  child: _EmptyOrders(onExplore: () => context.go('/shop')),
                ),
              (false, false, final OrdersListState s) => SliverPadding(
                padding: EdgeInsets.fromLTRB(
                  20,
                  16,
                  20,
                  MediaQuery.paddingOf(context).bottom + 24,
                ),
                sliver: SliverList.separated(
                  // Sentinel row at the end keeps the next page loading while
                  // the user scrolls — built only when hasMore is true.
                  itemCount: s.items.length + (s.hasMore ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 12),
                  itemBuilder: (context, index) {
                    if (index >= s.items.length) {
                      if (s.loadMoreError != null) {
                        return TextButton.icon(
                          onPressed: () => ref
                              .read(ordersControllerProvider.notifier)
                              .loadMore(),
                          icon: const Icon(Icons.refresh),
                          label: const Text(
                            'Could not load more. Tap to retry',
                          ),
                        );
                      }
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (!mounted) return;
                        ref.read(ordersControllerProvider.notifier).loadMore();
                      });
                      return const Padding(
                        padding: EdgeInsets.symmetric(vertical: 22),
                        child: Center(
                          child: SizedBox(
                            width: 26,
                            height: 26,
                            child: CircularProgressIndicator(strokeWidth: 2.4),
                          ),
                        ),
                      );
                    }
                    return _OrderCard(
                      order: s.items[index],
                      onClosed: _refreshOrders,
                    );
                  },
                ),
              ),
              (false, false, null) => const SliverToBoxAdapter(
                child: SizedBox.shrink(),
              ),
            },
          ],
        ),
      ),
    );
  }
}

/// Light header shared with Cart — title, counts, live refresh.
class _OrdersHero extends StatelessWidget {
  const _OrdersHero({
    required this.count,
    required this.inTransit,
    required this.onRefresh,
  });

  final int count;
  final int inTransit;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(
        20,
        MediaQuery.paddingOf(context).top + 12,
        20,
        20,
      ),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _OrdersHeaderButton(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () => Navigator.of(context).pop(),
              ),
              const Spacer(),
              _OrdersHeaderButton(
                icon: Icons.refresh_rounded,
                tooltip: 'Refresh orders',
                onTap: onRefresh,
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'My Orders',
            style: TextStyle(
              color: scheme.onSurface,
              fontSize: 26,
              fontWeight: FontWeight.w900,
              letterSpacing: -0.5,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            count == 0
                ? 'Track every purchase and delivery in one place.'
                : '$count ${count == 1 ? 'order' : 'orders'}'
                      '${inTransit > 0 ? ' · $inTransit in transit' : ''}',
            style: TextStyle(
              color: scheme.onSurfaceVariant,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrdersHeaderButton extends StatelessWidget {
  const _OrdersHeaderButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: tooltip,
      child: Material(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: scheme.outlineVariant),
            ),
            alignment: Alignment.center,
            child: Icon(icon, color: scheme.onSurface, size: 20),
          ),
        ),
      ),
    );
  }
}

class _EmptyOrders extends StatelessWidget {
  const _EmptyOrders({required this.onExplore});

  final VoidCallback onExplore;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 92,
              height: 92,
              decoration: BoxDecoration(
                color: AppColors.primary.withValues(alpha: 0.08),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.shopping_bag_outlined,
                size: 44,
                color: AppColors.primary.withValues(alpha: 0.6),
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              'No orders yet',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text(
              'When you shop on LidaPay, your orders and delivery tracking will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                height: 1.45,
                color: scheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 26),
            AppButton(label: 'Explore Shop', onPressed: onExplore),
          ],
        ),
      ),
    );
  }
}

class _OrderCard extends ConsumerWidget {
  const _OrderCard({required this.order, this.onClosed});

  final ShopOrder order;

  /// Called after the tracking sheet closes so the list picks up whatever
  /// progress happened while it was open.
  final VoidCallback? onClosed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final dateStr = DateFormat('dd MMM yyyy · HH:mm').format(order.placedAt);

    final (statusColor, statusIcon, statusLabel) = switch (order.status
        .toLowerCase()) {
      'delivered' => (
        AppColors.success,
        Icons.check_circle_rounded,
        'Delivered',
      ),
      'shipped' || 'out_for_delivery' => (
        AppColors.navy,
        Icons.local_shipping_rounded,
        'In Transit',
      ),
      'processing' ||
      'paid' => (AppColors.warning, Icons.inventory_2_rounded, 'Processing'),
      'cancelled' => (scheme.error, Icons.cancel_rounded, 'Cancelled'),
      _ => (scheme.onSurfaceVariant, Icons.schedule_rounded, 'Pending'),
    };

    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: scheme.outlineVariant),
        boxShadow: AppShadows.card(isDark),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () =>
              _openOrderDetailSheet(context, order, onClosed: onClosed),
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // The first item's image and name anchor the card; the
                    // reference line carries the remaining item count.
                    if (order.items.isEmpty)
                      Container(
                        width: 46,
                        height: 46,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.shopping_bag_outlined,
                          color: AppColors.primary,
                          size: 22,
                        ),
                      )
                    else
                      _OrderThumb(source: order.items.first.imageAsset),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (order.items.isNotEmpty)
                            Text(
                              order.items.first.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          Text(
                            order.items.length > 1
                                ? '+${order.items.length - 1} more · '
                                      '${order.reference}'
                                : order.reference,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: scheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Placed $dateStr',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(statusIcon, size: 13, color: statusColor),
                          const SizedBox(width: 5),
                          Text(
                            statusLabel,
                            style: TextStyle(
                              fontSize: 11.5,
                              color: statusColor,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Divider(height: 1, color: scheme.outlineVariant),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Text(
                      '${order.itemCount} '
                      '${order.itemCount == 1 ? 'item' : 'items'}',
                      style: TextStyle(
                        fontSize: 13,
                        color: scheme.onSurfaceVariant,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      _amount(order.currency, order.total),
                      style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w900,
                        color: AppColors.primary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Row(
                  children: [
                    Text(
                      'Track order',
                      style: TextStyle(
                        color: AppColors.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    SizedBox(width: 4),
                    Icon(
                      Icons.arrow_forward_rounded,
                      size: 14,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Rounded product thumbnail with a bag fallback when the item has no
/// image. `imageAsset` carries either a remote URL or a bundled asset.
class _OrderThumb extends StatelessWidget {
  const _OrderThumb({required this.source});

  final String source;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (source.trim().isEmpty) {
      return Container(
        width: 46,
        height: 46,
        decoration: BoxDecoration(
          color: AppColors.primary.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Icon(
          Icons.shopping_bag_outlined,
          color: AppColors.primary,
          size: 20,
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 46,
        height: 46,
        color: isDark ? Colors.white10 : const Color(0xFFF6F5FA),
        child: ProductImage(
          source: source,
          width: 46,
          height: 46,
          memCacheWidth: 92,
        ),
      ),
    );
  }
}

class _OrderDetailSheet extends ConsumerWidget {
  const _OrderDetailSheet({required this.order, this.scrollController});

  final ShopOrder order;

  /// Owned by the enclosing [DraggableScrollableSheet] — see
  /// `_openOrderDetailSheet` — so the tracking body can be pulled down too.
  final ScrollController? scrollController;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final trackingAsync = ref.watch(orderTrackingProvider(order.id));
    final isOnline = ref.watch(isOnlineProvider).valueOrNull ?? true;
    // The list row is a snapshot from when the screen loaded; the tracking
    // poll is the live source for courier status, carrier and tracking number.
    final liveTracking = trackingAsync.valueOrNull;
    final liveStatus = liveTracking?.status ?? order.status;
    final liveCarrier = liveTracking?.carrier ?? order.carrier;
    final liveTrackingNumber =
        liveTracking?.trackingNumber ?? order.trackingNumber;

    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkScaffold : theme.scaffoldBackgroundColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: SingleChildScrollView(
        controller: scrollController,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Order Details',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      Text(
                        order.reference,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  _amount(order.currency, order.total),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w900,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
            const Divider(height: 28),
            if (!isOnline) ...[
              const _OfflineOrderNotice(),
              const SizedBox(height: 16),
            ],
            const Text(
              'Delivery Tracking',
              style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _StatusPill(status: liveStatus),
                if (liveTrackingNumber != null)
                  Tooltip(
                    message: 'Copy tracking number',
                    child: InkWell(
                      borderRadius: BorderRadius.circular(10),
                      onTap: () {
                        Clipboard.setData(
                          ClipboardData(text: liveTrackingNumber),
                        );
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('Tracking number copied'),
                            duration: Duration(seconds: 2),
                          ),
                        );
                      },
                      child: Container(
                        height: 44,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 180),
                              child: Text(
                                '${liveCarrier != null ? '$liveCarrier · ' : ''}$liveTrackingNumber',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.labelSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Icon(
                              Icons.copy_rounded,
                              size: 14,
                              color: scheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            trackingAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Column(
                  children: [
                    AppSkeleton(height: 40, borderRadius: 12),
                    SizedBox(height: 8),
                    AppSkeleton(height: 40, borderRadius: 12),
                  ],
                ),
              ),
              error: (err, _) => Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text('Tracking update unavailable: $err'),
              ),
              data: (tracking) {
                if (tracking == null || tracking.events.isEmpty) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Text(
                      'Package is being prepared at our fulfillment center.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Keep the map reachable before the first GPS fix too. The
                    // full-screen view explains that waiting state rather than
                    // pretending the rider is already moving.
                    if (liveStatus != 'pending' &&
                        liveStatus != 'cancelled') ...[
                      _LiveMapEntryCard(
                        hasLiveLocation:
                            tracking.lastDriverLocation != null &&
                            !tracking.lastDriverLocation!.isStale(),
                        hasDestination: _dropOffPin(tracking) != null,
                        onTap: () => showLiveDeliveryMap(context, order),
                      ),
                      const SizedBox(height: 14),
                    ],
                    // The rider card appears from `driver_assigned` onwards —
                    // name, masked phone and vehicle only, by design.
                    if (tracking.courierDriver != null) ...[
                      _CourierDriverCard(driver: tracking.courierDriver!),
                      const SizedBox(height: 14),
                    ],
                    if (tracking.deliveredAt != null ||
                        tracking.estimatedDeliveryDate != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Row(
                          children: [
                            Icon(
                              tracking.deliveredAt != null
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.schedule_rounded,
                              size: 16,
                              color: tracking.deliveredAt != null
                                  ? AppColors.success
                                  : AppColors.primary,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                tracking.deliveredAt != null
                                    ? 'Delivered ${DateFormat('dd MMM yyyy · HH:mm').format(tracking.deliveredAt!)}'
                                    : 'Estimated delivery ${DateFormat('dd MMM yyyy').format(tracking.estimatedDeliveryDate!)}',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: tracking.deliveredAt != null
                                      ? AppColors.success
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    // Oldest first: the timeline reads top to bottom the way
                    // the parcel moved, with the newest step (and its dot)
                    // closing the line.
                    for (var i = 0; i < tracking.events.length; i++)
                      _TrackingEventRow(
                        event: tracking.events[i],
                        isLast: i == tracking.events.length - 1,
                        isLatest: i == tracking.events.length - 1,
                        onMapTap:
                            const {
                              'picked_up',
                              'out_for_delivery',
                              'shipped',
                            }.contains(tracking.events[i].status.toLowerCase())
                            ? () => showLiveDeliveryMap(context, order)
                            : null,
                      ),
                  ],
                );
              },
            ),
            if (order.items.isNotEmpty) ...[
              const Divider(height: 28),
              const Text(
                'Items in this order',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              ...order.items.map(
                (item) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item.quantity}× ${item.name}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            // SKU is the fulfilment key the courier/partner
                            // picks by — surface it when the snapshot has one.
                            if (item.sku != null && item.sku!.isNotEmpty)
                              Text(
                                'SKU ${item.sku}',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  letterSpacing: 0.3,
                                ),
                              ),
                          ],
                        ),
                      ),
                      Text(
                        _amount(order.currency, item.price * item.quantity),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            if (order.subtotal != null ||
                (order.discount ?? 0) > 0 ||
                (order.deliveryFee ?? 0) > 0) ...[
              const Divider(height: 28),
              if (order.subtotal != null)
                _OrderTotalRow(
                  label: 'Subtotal',
                  value: _amount(order.currency, order.subtotal!),
                ),
              if ((order.discount ?? 0) > 0)
                _OrderTotalRow(
                  label: 'Discount',
                  value: '-${_amount(order.currency, order.discount!)}',
                ),
              if ((order.deliveryFee ?? 0) > 0)
                _OrderTotalRow(
                  label: 'Delivery fee',
                  value: _amount(order.currency, order.deliveryFee!),
                ),
              if ((order.deliveryDistanceKm ?? 0) > 0)
                _OrderTotalRow(
                  label: 'Delivery distance',
                  value: '${order.deliveryDistanceKm!.toStringAsFixed(1)} km',
                ),
              _OrderTotalRow(
                label: 'Total',
                value: _amount(order.currency, order.total),
                emphasized: true,
              ),
            ],
            if (order.shippingAddress != null) ...[
              const Divider(height: 28),
              const Text(
                'Deliver to',
                style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 6),
              Text(
                order.shippingAddress!.fullName,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                order.shippingAddress!.summary,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (order.shippingAddress!.phone.isNotEmpty)
                Text(
                  order.shippingAddress!.phone,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              // The exact drop-off pin the courier routes to — surfaced so the
              // customer can confirm it is their gate/landmark before handover.
              if (order.shippingAddress!.hasDeliveryPin)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.place_outlined,
                        size: 13,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${order.shippingAddress!.latitude!.toStringAsFixed(5)}, '
                        '${order.shippingAddress!.longitude!.toStringAsFixed(5)}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w600,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
            if (_needsPayment(order)) ...[
              const SizedBox(height: 24),
              AppButton(
                label: 'Pay now · ${_amount(order.currency, order.total)}',
                icon: const Icon(
                  Icons.lock_outline_rounded,
                  color: Colors.white,
                  size: 18,
                ),
                onPressed: isOnline
                    ? () => _payPendingOrder(context, ref, order)
                    : null,
              ),
            ],
            if (order.canBeCancelled) ...[
              const SizedBox(height: 24),
              OutlinedButton.icon(
                icon: const Icon(Icons.cancel_outlined),
                label: const Text('Cancel Order'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: scheme.error,
                  side: BorderSide(color: scheme.error),
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: isOnline ? () => _confirmCancel(context, ref) : null,
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _confirmCancel(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: const Text('Cancel Order?'),
        content: const Text(
          'Are you sure you want to cancel this order? If paid, a refund will be processed to your original payment method.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('Keep Order'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(context).colorScheme.error,
            ),
            onPressed: () async {
              Navigator.pop(dialogCtx);
              Navigator.pop(context);
              try {
                await ref.read(shopRepositoryProvider).cancelOrder(order.id);
                ref.invalidate(userOrdersProvider);
                ref.invalidate(ordersControllerProvider);
                HapticFeedback.mediumImpact();
              } catch (e) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Could not cancel order: $e')),
                  );
                }
              }
            },
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );
  }
}

/// Money row in the order-detail totals block.
class _OrderTotalRow extends StatelessWidget {
  const _OrderTotalRow({
    required this.label,
    required this.value,
    this.emphasized = false,
  });

  final String label;
  final String value;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: theme.textTheme.bodyMedium),
          Text(
            value,
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: emphasized ? FontWeight.w900 : FontWeight.w700,
              color: emphasized ? AppColors.primary : null,
            ),
          ),
        ],
      ),
    );
  }
}

class _OfflineOrderNotice extends StatelessWidget {
  const _OfflineOrderNotice();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: scheme.tertiaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(
            Icons.cloud_off_outlined,
            size: 17,
            color: scheme.onTertiaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Saved order snapshot — live tracking, payment, and cancellation need internet.',
              style: TextStyle(
                color: scheme.onTertiaryContainer,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Order lifecycle pill for the tracking header — maps the backend status
/// (`pending → paid → processing → shipped → delivered`, plus cancelled /
/// refunded) onto a short customer-facing label.
class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});

  final String status;

  static const _labels = {
    'pending': ('Placed', AppColors.warning),
    'paid': ('Paid', AppColors.primary),
    'processing': ('Processing', AppColors.violet),
    'shipped': ('Shipped', AppColors.primary),
    'delivered': ('Delivered', AppColors.success),
    'cancelled': ('Cancelled', AppColors.error),
    'refunded': ('Refunded', AppColors.error),
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final normalized = status.toLowerCase();
    final (label, color) =
        _labels[normalized] ??
        (normalized.isEmpty ? 'Placed' : normalized, scheme.onSurfaceVariant);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

/// "Your rider" card for `courierDriver`. The backend only ever exposes a
/// name, a masked phone and a plain vehicle description — there is no
/// dialable number, partner driver id or registration to act on.
class _CourierDriverCard extends StatelessWidget {
  const _CourierDriverCard({required this.driver});

  final CourierDriver driver;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final vehicle = driver.vehicleLabel;
    final phone = driver.phoneMasked;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.primaryTint.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.18)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.12),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: const Icon(
              Icons.two_wheeler_rounded,
              color: AppColors.primary,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'YOUR RIDER',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.6,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  vehicle.isEmpty ? driver.name : '${driver.name} · $vehicle',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (phone != null && phone.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Row(
                      children: [
                        Icon(
                          Icons.phone_iphone_rounded,
                          size: 13,
                          color: scheme.onSurfaceVariant,
                        ),
                        const SizedBox(width: 4),
                        Text(
                          phone,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LiveMapEntryCard extends StatelessWidget {
  const _LiveMapEntryCard({
    required this.hasLiveLocation,
    required this.hasDestination,
    required this.onTap,
  });

  final bool hasLiveLocation;
  final bool hasDestination;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final subtitle = hasLiveLocation
        ? 'See your courier moving towards your delivery pin'
        : hasDestination
        ? 'Your destination is ready; courier GPS appears after pickup'
        : 'Open the delivery map for the latest courier status';

    return Material(
      color: isDark ? AppColors.darkSurface : Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                AppColors.primary.withValues(alpha: isDark ? 0.16 : 0.08),
                isDark ? AppColors.darkSurface : Colors.white,
              ],
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.primary,
                  borderRadius: BorderRadius.circular(15),
                ),
                child: const Icon(
                  Icons.map_rounded,
                  color: Colors.white,
                  size: 25,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Track delivery on map',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 11.5,
                        height: 1.35,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                    if (hasLiveLocation) ...[
                      const SizedBox(height: 7),
                      const Row(
                        children: [
                          Icon(Icons.circle, size: 7, color: AppColors.success),
                          SizedBox(width: 5),
                          Text(
                            'LIVE COURIER LOCATION',
                            style: TextStyle(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.45,
                              color: AppColors.success,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.arrow_forward_ios_rounded,
                size: 17,
                color: AppColors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Timeline row for a tracking event — dot + connector line. Real courier
/// events often arrive without `message`, so the row always shows the status
/// label, then the partner's message/location only when present.
class _TrackingEventRow extends StatelessWidget {
  const _TrackingEventRow({
    required this.event,
    required this.isLast,
    required this.isLatest,
    this.onMapTap,
  });

  final TrackingTimelineEvent event;
  final bool isLast;
  final bool isLatest;
  final VoidCallback? onMapTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final warning = event.isWarning;
    final time = event.timestamp != null
        ? DateFormat('dd MMM · HH:mm').format(event.timestamp!)
        : '';
    final dotColor = warning
        ? scheme.error
        : isLatest
        ? AppColors.primary
        : scheme.outlineVariant;
    final detail = event.detail;
    final proof = event.proofOfDelivery;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Column(
            children: [
              Container(
                width: 12,
                height: 12,
                margin: const EdgeInsets.only(top: 4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: dotColor,
                  border: isLatest && !warning
                      ? Border.all(
                          color: AppColors.primary.withValues(alpha: 0.3),
                          width: 3,
                        )
                      : null,
                ),
              ),
              if (!isLast)
                Expanded(
                  child: Container(
                    width: 2,
                    color: scheme.outlineVariant.withValues(alpha: 0.5),
                  ),
                ),
            ],
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: onMapTap,
              borderRadius: BorderRadius.circular(10),
              child: Padding(
                padding: const EdgeInsets.only(bottom: 18),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      event.title,
                      style: TextStyle(
                        fontWeight: isLatest
                            ? FontWeight.w800
                            : FontWeight.w600,
                        fontSize: 13.5,
                        color: warning ? scheme.error : null,
                      ),
                    ),
                    if (onMapTap != null)
                      const Padding(
                        padding: EdgeInsets.only(top: 4),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.map_outlined,
                              size: 14,
                              color: AppColors.primary,
                            ),
                            SizedBox(width: 5),
                            Text(
                              'View live map',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primary,
                              ),
                            ),
                            SizedBox(width: 3),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 13,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                    if (detail != null)
                      Text(
                        detail,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: scheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    if (event.location != null)
                      Text(
                        event.location!,
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    if (proof != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(
                              Icons.verified_rounded,
                              size: 14,
                              color: AppColors.success,
                            ),
                            const SizedBox(width: 5),
                            Expanded(
                              child: Text(
                                proof,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.success,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (time.isNotEmpty)
                      Text(
                        time,
                        style: TextStyle(fontSize: 11.5, color: scheme.outline),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
