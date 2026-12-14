import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/network/connectivity_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/feedback_views.dart';
import '../../../core/widgets/product_image.dart';
import '../../../core/widgets/skeleton.dart';
import '../../../core/widgets/surface_card.dart';
import '../../auth/data/auth_models.dart';
import '../../auth/providers.dart';
import '../../payments/data/payment_models.dart';
import '../../payments/data/pending_payment.dart';
import '../../payments/providers.dart';
import '../../payments/widgets/payment_awaiting_panel.dart';
import '../../payments/widgets/payment_method_selector.dart';
import '../../payments/widgets/payment_status_sheet.dart';
import '../data/shop_models.dart';
import '../providers.dart';
import '../widgets/shipping_address_sheet.dart';
import 'checkout_success_screen.dart';

class CartScreen extends ConsumerStatefulWidget {
  const CartScreen({super.key});

  @override
  ConsumerState<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends ConsumerState<CartScreen>
    with WidgetsBindingObserver {
  bool _checkingOut = false;
  bool _quoting = false;
  ShopOrder? _pendingOrder;
  ShippingAddress? _pendingAddress;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        ref.read(paymentSessionProvider).phase ==
            PaymentPhase.awaitingCallback) {
      ref.read(paymentSessionProvider.notifier).recheck();
    }
  }

  /// Contract order: collect the postal delivery address (with map pin),
  /// ask the server for a delivery quote so the customer sees the exact
  /// total, then create the order via `POST /api/v1/shop/checkout` and
  /// launch ExpressPay (`card`). The app never computes or sends the fee.
  Future<void> _checkout() async {
    final user = ref.read(authSessionProvider)?.user;
    final cartData = ref.read(cartProvider).valueOrNull;
    if (cartData == null || cartData.items.isEmpty) return;
    if (!ref.read(connectivityServiceProvider).isOnline) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Checkout requires an internet connection.'),
        ),
      );
      return;
    }
    final pendingChanges =
        ref.read(pendingCartOperationsCountProvider).valueOrNull ?? 0;
    if (pendingChanges > 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your offline cart changes are still syncing. Try again shortly.',
          ),
        ),
      );
      return;
    }

    final address = await showShippingAddressSheet(
      context: context,
      user: user,
      initial: _pendingAddress,
    );
    if (!mounted || address == null) return;

    // Remember the drop-off on the profile so the next checkout prefills it
    // and the Profile tab shows where this customer receives orders. Fired
    // without awaiting — a profile write must never delay the purchase.
    unawaited(_saveAddressToProfile(user, address));

    // Quote before ordering: checkout creates the order and clears the cart,
    // so the destination-priced total must be confirmed beforehand.
    setState(() => _quoting = true);
    DeliveryQuote? quote;
    String? quoteError;
    try {
      quote = await ref.read(shopRepositoryProvider).getDeliveryQuote(address);
    } on ApiException catch (e) {
      quoteError = e.message;
    } catch (_) {
      quoteError = 'Could not calculate delivery for this address.';
    }
    if (!mounted) return;
    setState(() => _quoting = false);

    if (quote == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            quoteError ?? 'Could not calculate delivery for this address.',
          ),
        ),
      );
      return;
    }

    final confirmed = await _confirmQuote(quote, cartData, address);
    if (!mounted || !confirmed) return;

    setState(() => _checkingOut = true);
    final order = await ref
        .read(cartProvider.notifier)
        .checkout(address, paymentMethod: 'card');
    if (!mounted) return;
    setState(() => _checkingOut = false);

    if (order == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Checkout failed — your cart is unchanged. Try again.'),
        ),
      );
      return;
    }
    _pendingOrder = order;
    _pendingAddress = address;
    ref.read(lastOrderProvider.notifier).state = order;

    final fee = order.deliveryFee ?? 0;
    final summaryParts = <String>[
      'Order ${order.reference}',
      '${cartData.itemCount} ${cartData.itemCount == 1 ? 'item' : 'items'}',
      if (fee > 0) 'Delivery ${Formatters.currency(fee)}',
    ];
    await _runPaymentFlow(order, summaryParts.join(' · '), user);
  }

  /// Method sheet → live status sheet. The status sheet owns the whole
  /// prompt → approval → receipt (or failure) window, so the customer never
  /// taps "Send Prompt" into silence.
  Future<void> _runPaymentFlow(
    ShopOrder order,
    String summary,
    UserProfile? user, {
    PaymentMethod initialMethod = PaymentMethod.mobileMoney,
  }) async {
    final choice = await showPaymentMethodSheet(
      context: context,
      amountLabel: Formatters.currency(order.total),
      orderSummary: summary,
      registeredNumber: user?.contactPhone ?? '',
      showMobileMoney: true,
      initialMethod: initialMethod,
    );
    if (!mounted) return;
    if (choice == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Order ${order.reference} was placed — complete payment from My '
            'Orders any time.',
          ),
        ),
      );
      return;
    }

    final notifier = ref.read(paymentSessionProvider.notifier);
    final outcome = await showPaymentStatusSheet(
      context: context,
      amountLabel: Formatters.currency(order.total),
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
    if (!mounted) return;

    final phase = ref.read(paymentSessionProvider).phase;
    if (phase == PaymentPhase.completed) {
      final paid = _pendingOrder ?? order;
      _pendingOrder = null;
      notifier.reset();
      ref.invalidate(userOrdersProvider);
      ref.invalidate(ordersControllerProvider);
      if (outcome == PaymentFlowOutcome.viewOrder) {
        await Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CheckoutSuccessScreen(
              order: paid,
              deliveryAddress: _pendingAddress,
            ),
          ),
        );
      }
      return;
    }
    if (outcome == PaymentFlowOutcome.tryCard) {
      await _runPaymentFlow(
        order,
        summary,
        user,
        initialMethod: PaymentMethod.card,
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Order ${order.reference} is placed — finish payment any time from '
          'My Orders.',
        ),
      ),
    );
  }

  /// Copies the confirmed drop-off onto the user profile (`PUT
  /// /users/profile/update`). Only destination fields are written: the
  /// recipient typed on the sheet may not be the account holder, so the
  /// saved name and phone stay untouched.
  Future<void> _saveAddressToProfile(
    UserProfile? user,
    ShippingAddress address,
  ) async {
    if (user == null) return;
    final unchanged =
        address.addressLine1 == user.street &&
        address.city == user.city &&
        address.region == user.region &&
        address.country == user.country &&
        (address.postalCode.isEmpty ||
            address.postalCode == user.digitalAddress) &&
        address.latitude == user.latitude &&
        address.longitude == user.longitude;
    if (unchanged) return;
    try {
      await ref
          .read(authSessionProvider.notifier)
          .updateProfile(
            ProfileUpdateRequest(
              firstName: user.firstName,
              lastName: user.lastName,
              email: user.email,
              phoneNumber: user.phoneNumber,
              street: address.addressLine1,
              city: address.city,
              region: address.region,
              country: address.country,
              digitalAddress: address.postalCode,
              latitude: address.latitude,
              longitude: address.longitude,
            ),
          );
    } catch (_) {
      // Offline or a backend that ignores address fields — the address still
      // travels with this order, and the cart keeps its in-memory copy.
    }
  }

  /// Shows the destination-priced breakdown and returns true only when the
  /// customer accepts that exact total.
  Future<bool> _confirmQuote(
    DeliveryQuote quote,
    Cart cart,
    ShippingAddress address,
  ) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _CheckoutQuoteSheet(
        quote: quote,
        itemCount: cart.itemCount,
        address: address,
      ),
    );
    return confirmed ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cart = ref.watch(cartProvider);
    final cartData = cart.valueOrNull;

    ref.listen<PaymentSessionState>(paymentSessionProvider, (prev, next) {
      if (!mounted) return;
      if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
        if (next.phase == PaymentPhase.completed) {
          ref.invalidate(userOrdersProvider);
          ref.invalidate(ordersControllerProvider);
        }
        return;
      }
      if (next.phase == PaymentPhase.completed &&
          next.shopOrderNumber != null) {
        final order =
            _pendingOrder ??
            ref.read(lastOrderProvider) ??
            ShopOrder(
              id: next.shopOrderNumber!,
              reference: next.shopOrderNumber!,
              itemCount: 1,
              total: 0,
              currency: 'GHS',
              placedAt: DateTime.now(),
              paymentStatus: 'paid',
              status: 'processing',
            );
        _pendingOrder = null;
        ref.read(paymentSessionProvider.notifier).reset();
        ref.invalidate(userOrdersProvider);
        ref.invalidate(ordersControllerProvider);
        Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => CheckoutSuccessScreen(
              order: order,
              deliveryAddress: _pendingAddress,
            ),
          ),
        );
      } else if (next.phase == PaymentPhase.failed &&
          prev?.phase != PaymentPhase.failed) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(next.message ?? 'Payment could not be completed.'),
          ),
        );
      }
    });

    final paymentActive = ref.watch(
      paymentSessionProvider.select(
        (s) => s.phase != PaymentPhase.idle && s.pending != null,
      ),
    );
    final itemCount = cart.valueOrNull?.itemCount ?? 0;
    final isOnline = ref.watch(isOnlineProvider).valueOrNull ?? true;
    final pendingCartChanges =
        ref.watch(pendingCartOperationsCountProvider).valueOrNull ?? 0;
    final syncNotice = ref.watch(cartSyncNoticeProvider);
    final checkoutBlocked = !isOnline || pendingCartChanges > 0;

    return Scaffold(
      body: Column(
        children: [
          _CartHeroHeader(
            itemCount: itemCount,
            canClear:
                (cart.valueOrNull?.items.isNotEmpty ?? false) && !paymentActive,
            onBack: () => context.pop(),
            onOpenOrders: () => context.push(AppRoutes.orders),
            onClear: () => ref.read(cartProvider.notifier).clear(),
          ),
          if (!isOnline || pendingCartChanges > 0)
            _CartOfflineNotice(
              isOnline: isOnline,
              pendingChanges: pendingCartChanges,
            ),
          if (syncNotice != null)
            _CartSyncNotice(
              message: syncNotice,
              onDismiss: () =>
                  ref.read(cartSyncNoticeProvider.notifier).state = null,
            ),
          Expanded(
            child: paymentActive
                ? const PaymentAwaitingPanel()
                : cartData == null
                ? (cart.isLoading
                      ? ListView(
                          physics: const NeverScrollableScrollPhysics(),
                          padding: const EdgeInsets.all(20),
                          children: const [
                            AppSkeleton(height: 92, borderRadius: 24),
                            SizedBox(height: 12),
                            AppSkeleton(height: 92, borderRadius: 24),
                            SizedBox(height: 12),
                            AppSkeleton(height: 92, borderRadius: 24),
                            SizedBox(height: 24),
                            AppSkeleton(height: 120, borderRadius: 24),
                          ],
                        )
                      : ErrorView(
                          message:
                              cart.error?.toString() ??
                              'Could not load your cart.',
                          onRetry: () => ref.read(cartProvider.notifier).load(),
                        ))
                : cartData.items.isEmpty
                ? EmptyView(
                    title: 'Your cart is empty',
                    subtitle: 'Browse the shop and add something you like.',
                    icon: Icons.shopping_cart_outlined,
                    action: TextButton(
                      onPressed: () => context.pop(),
                      child: const Text('Continue shopping'),
                    ),
                  )
                : Column(
                    children: [
                      if (cart.isLoading && cart.hasValue)
                        const LinearProgressIndicator(
                          minHeight: 2,
                          backgroundColor: Colors.transparent,
                        ),
                      Expanded(
                        child: ListView.separated(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                          itemCount: cartData.items.length,
                          separatorBuilder: (_, _) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) => _CartLine(
                            item: cartData.items[index],
                            updating: cart is AsyncLoading,
                          ),
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.fromLTRB(
                          22,
                          18,
                          22,
                          MediaQuery.paddingOf(context).bottom + 18,
                        ),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.darkSurface : Colors.white,
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(28),
                          ),
                          border: Border(
                            top: BorderSide(
                              color: isDark
                                  ? Colors.white10
                                  : const Color(0xFFECEAF2),
                            ),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(
                                alpha: isDark ? 0.35 : 0.06,
                              ),
                              blurRadius: 20,
                              offset: const Offset(0, -6),
                            ),
                          ],
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _SummaryRow(
                              label:
                                  'Subtotal (${cartData.itemCount} ${cartData.itemCount == 1 ? 'item' : 'items'})',
                              value: Formatters.currency(cartData.subtotal),
                            ),
                            if (cartData.discount > 0) ...[
                              const SizedBox(height: 8),
                              _SummaryRow(
                                label: 'Discount',
                                value:
                                    '-${Formatters.currency(cartData.discount)}',
                                valueColor: AppColors.success,
                              ),
                            ],
                            const SizedBox(height: 8),
                            const _SummaryRow(
                              label: 'Delivery fee',
                              value: 'Set at checkout',
                            ),
                            const SizedBox(height: 12),
                            Divider(
                              height: 1,
                              color: Theme.of(context).dividerColor,
                            ),
                            const SizedBox(height: 12),
                            // Labelled "Items total" on purpose: the delivery
                            // fee is priced by the server after the address and
                            // pin are known, so this figure is not the final
                            // payable amount.
                            _SummaryRow(
                              label: 'Items total',
                              value: Formatters.currency(cartData.total),
                              emphasized: true,
                            ),
                            const SizedBox(height: 16),
                            AppButton(
                              label:
                                  'Checkout · ${Formatters.currency(cartData.total)}',
                              icon: const Icon(
                                Icons.lock_outline_rounded,
                                color: Colors.white,
                                size: 18,
                              ),
                              loading: _checkingOut || _quoting,
                              onPressed:
                                  (_checkingOut || _quoting || checkoutBlocked)
                                  ? null
                                  : _checkout,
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

class _CartOfflineNotice extends StatelessWidget {
  const _CartOfflineNotice({
    required this.isOnline,
    required this.pendingChanges,
  });

  final bool isOnline;
  final int pendingChanges;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final syncing = isOnline && pendingChanges > 0;
    final message = syncing
        ? 'Syncing your offline cart changes…'
        : pendingChanges > 0
        ? '$pendingChanges cart ${pendingChanges == 1 ? 'change' : 'changes'} will sync when you reconnect.'
        : 'You are viewing a saved cart. Checkout is unavailable offline.';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 9),
      color: scheme.tertiaryContainer,
      child: Row(
        children: [
          Icon(
            syncing ? Icons.sync_rounded : Icons.cloud_off_outlined,
            size: 17,
            color: scheme.onTertiaryContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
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

/// A cart edit the server permanently rejected (e.g. the product sold out).
/// The outbox cannot retry it, so the reason is shown until dismissed instead
/// of the quantity silently reverting.
class _CartSyncNotice extends StatelessWidget {
  const _CartSyncNotice({required this.message, required this.onDismiss});

  final String message;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 9, 4, 9),
      color: scheme.errorContainer,
      child: Row(
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 17,
            color: scheme.onErrorContainer,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: scheme.onErrorContainer,
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          IconButton(
            onPressed: onDismiss,
            tooltip: 'Dismiss',
            visualDensity: VisualDensity.compact,
            icon: Icon(
              Icons.close_rounded,
              size: 18,
              color: scheme.onErrorContainer,
            ),
          ),
        ],
      ),
    );
  }
}

class _CartHeroHeader extends StatelessWidget {
  const _CartHeroHeader({
    required this.itemCount,
    required this.canClear,
    required this.onBack,
    required this.onOpenOrders,
    required this.onClear,
  });

  final int itemCount;
  final bool canClear;
  final VoidCallback onBack;
  final VoidCallback onOpenOrders;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(20, topInset + 12, 20, 18),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        border: Border(
          bottom: BorderSide(
            color: Theme.of(context).colorScheme.outlineVariant,
          ),
        ),
      ),
      child: Row(
        children: [
          _HeaderIconBtn(
            icon: Icons.arrow_back_rounded,
            tooltip: 'Back',
            onTap: onBack,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        'My Cart',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onSurface,
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ),
                    if (itemCount > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primary,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$itemCount ${itemCount == 1 ? 'item' : 'items'}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  'Review your items before checkout',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          _HeaderIconBtn(
            icon: Icons.local_shipping_outlined,
            tooltip: 'My Orders & Courier Tracking',
            onTap: onOpenOrders,
          ),
          if (canClear) ...[
            const SizedBox(width: 8),
            _HeaderIconBtn(
              icon: Icons.delete_sweep_outlined,
              tooltip: 'Clear cart',
              onTap: onClear,
            ),
          ],
        ],
      ),
    );
  }
}

class _HeaderIconBtn extends StatelessWidget {
  const _HeaderIconBtn({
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

class _CartLine extends ConsumerWidget {
  const _CartLine({required this.item, required this.updating});

  final CartItem item;
  final bool updating;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final product = item.product;

    return SurfaceCard(
      padding: const EdgeInsets.all(14),
      radius: 24,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: ProductImage(
              source: product.imageAsset,
              width: 68,
              height: 68,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        product.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          height: 1.25,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Tooltip(
                      message: 'Remove ${product.name}',
                      child: InkWell(
                        onTap: updating
                            ? null
                            : () => ref
                                  .read(cartProvider.notifier)
                                  .remove(product),
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 44,
                          height: 44,
                          child: Icon(
                            Icons.delete_outline_rounded,
                            size: 20,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  Formatters.currency(product.price),
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Tooltip(
                            message: item.quantity <= 1
                                ? 'Remove from cart'
                                : 'Decrease quantity',
                            child: InkWell(
                              onTap: updating
                                  ? null
                                  : () => ref
                                        .read(cartProvider.notifier)
                                        .setQuantity(
                                          product,
                                          item.quantity - 1,
                                        ),
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: 40,
                                height: 40,
                                child: Icon(
                                  item.quantity <= 1
                                      ? Icons.delete_outline_rounded
                                      : Icons.remove_rounded,
                                  size: 18,
                                  color: item.quantity <= 1
                                      ? scheme.error
                                      : null,
                                ),
                              ),
                            ),
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              '${item.quantity}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                          Tooltip(
                            message:
                                product.stock > 0 &&
                                    item.quantity >= product.stock
                                ? 'Out of stock'
                                : 'Increase quantity',
                            child: InkWell(
                              onTap:
                                  updating ||
                                      (product.stock > 0 &&
                                          item.quantity >= product.stock)
                                  ? null
                                  : () => ref
                                        .read(cartProvider.notifier)
                                        .setQuantity(
                                          product,
                                          item.quantity + 1,
                                        ),
                              borderRadius: BorderRadius.circular(10),
                              child: const SizedBox(
                                width: 40,
                                height: 40,
                                child: Icon(Icons.add_rounded, size: 18),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerRight,
                        child: Text(
                          Formatters.currency(item.lineTotal),
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15.5,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.emphasized = false,
    this.valueColor,
  });

  final String label;
  final String value;
  final bool emphasized;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final style = emphasized
        ? Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w800)
        : Theme.of(context).textTheme.bodyMedium;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: Text(label, style: style)),
        const SizedBox(width: 12),
        Text(
          value,
          style: valueColor != null
              ? style?.copyWith(color: valueColor, fontWeight: FontWeight.w700)
              : style,
        ),
      ],
    );
  }
}

/// Pre-checkout review built from `POST /shop/delivery/quote`: the customer
/// accepts the exact destination-priced total before an order is created.
class _CheckoutQuoteSheet extends StatelessWidget {
  const _CheckoutQuoteSheet({
    required this.quote,
    required this.itemCount,
    required this.address,
  });

  final DeliveryQuote quote;
  final int itemCount;
  final ShippingAddress address;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final duration = quote.estimatedDurationMinutes;
    final distance = quote.estimatedDistanceKm;
    final estimatedItems = quote.estimatedWeightItems;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.86,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      padding: EdgeInsets.fromLTRB(
        22,
        12,
        22,
        MediaQuery.paddingOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: scheme.onSurfaceVariant.withValues(alpha: 0.3),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'Review delivery',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              address.summary,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 18),
            _SummaryRow(
              label: 'Items ($itemCount)',
              value: Formatters.currency(quote.subtotal),
            ),
            if (quote.discount > 0) ...[
              const SizedBox(height: 8),
              _SummaryRow(
                label: 'Discount',
                value: '-${Formatters.currency(quote.discount)}',
                valueColor: AppColors.success,
              ),
            ],
            const SizedBox(height: 8),
            _SummaryRow(
              label: 'Delivery fee',
              value: Formatters.currency(quote.deliveryFee),
            ),
            const SizedBox(height: 12),
            Divider(height: 1, color: scheme.outlineVariant),
            const SizedBox(height: 12),
            _SummaryRow(
              label: 'Total to pay',
              value: Formatters.currency(quote.total),
              emphasized: true,
            ),
            if (duration != null || distance != null) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.schedule_rounded,
                      size: 16,
                      color: AppColors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        [
                          if (duration != null)
                            'Arrives in about $duration min',
                          if (distance != null)
                            '${distance.toStringAsFixed(1)} km route',
                        ].join(' · '),
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            // Fallback weights never block the order — they are disclosed so
            // the customer knows why the fee could move slightly.
            if (quote.weightEstimated) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: AppColors.warning.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 16,
                      color: AppColors.warning,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        estimatedItems.isEmpty
                            ? 'Estimated weight — the delivery fee is based on '
                                  'an estimated weight for some items.'
                            : 'Estimated weight — delivery is priced from an '
                                  'estimated weight for: '
                                  '${estimatedItems.take(3).join(', ')}'
                                  '${estimatedItems.length > 3 ? '…' : ''}.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            AppButton(
              label: 'Place order · ${Formatters.currency(quote.total)}',
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: 4),
            Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).pop(false),
                child: const Text('Back to cart'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
