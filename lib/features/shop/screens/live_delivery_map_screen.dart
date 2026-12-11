import 'package:flutter/foundation.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/geo_distance.dart';
import '../data/shop_models.dart';
import '../providers.dart';

/// Opens the full-screen, automatically refreshing delivery map.
Future<void> showLiveDeliveryMap(BuildContext context, ShopOrder order) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => LiveDeliveryMapScreen(order: order)),
  );
}

/// Uber-style customer tracking: the rider and destination stay on the map,
/// while the bottom card explains exactly what is happening. The screen never
/// invents a rider position — before the partner's first GPS fix it shows the
/// destination and a clear waiting state instead.
class LiveDeliveryMapScreen extends ConsumerWidget {
  const LiveDeliveryMapScreen({super.key, required this.order});

  final ShopOrder order;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final trackingAsync = ref.watch(orderTrackingProvider(order.id));
    final tracking = trackingAsync.valueOrNull ?? _snapshot(order);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: scheme.surface.withValues(alpha: 0.96),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Live delivery',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            Text(
              order.reference,
              style: TextStyle(fontSize: 11.5, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh delivery status',
            onPressed: () => ref.invalidate(orderTrackingProvider(order.id)),
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: Stack(
        children: [
          Positioned.fill(
            child: _LiveMapCanvas(order: order, tracking: tracking),
          ),
          Positioned(
            top: 14,
            left: 16,
            right: 16,
            child: _MapStatusBanner(tracking: tracking),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: SafeArea(
              top: false,
              minimum: const EdgeInsets.fromLTRB(14, 0, 14, 14),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.sizeOf(context).height * 0.48,
                ),
                child: SingleChildScrollView(
                  child: _DeliveryStatusCard(order: order, tracking: tracking),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The order list payload is enough to paint instantly while the first
  /// tracking response is in flight; subsequent polls replace this snapshot.
  static ShopOrderTracking _snapshot(ShopOrder order) => ShopOrderTracking(
    orderId: order.id,
    orderNumber: order.reference,
    status: order.status,
    carrier: order.carrier,
    trackingNumber: order.trackingNumber,
    shippingAddress: order.shippingAddress,
    events: order.deliveryUpdates,
  );
}

class _LiveMapCanvas extends StatefulWidget {
  const _LiveMapCanvas({required this.order, required this.tracking});

  final ShopOrder order;
  final ShopOrderTracking tracking;

  @override
  State<_LiveMapCanvas> createState() => _LiveMapCanvasState();
}

class _LiveMapCanvasState extends State<_LiveMapCanvas> {
  GoogleMapController? _controller;

  DriverLocation? get _driver => widget.tracking.lastDriverLocation;

  ShippingAddress? get _address =>
      widget.tracking.shippingAddress ?? widget.order.shippingAddress;

  LatLng? get _driverPoint {
    final driver = _driver;
    if (driver == null) return null;
    return LatLng(driver.latitude, driver.longitude);
  }

  LatLng? get _destination {
    final address = _address;
    if (address == null || !address.hasDeliveryPin) return null;
    return LatLng(address.latitude!, address.longitude!);
  }

  LatLng get _center =>
      _driverPoint ??
      _destination ??
      const LatLng(5.6037, -0.1870); // Accra — neutral empty-map viewport.

  @override
  void didUpdateWidget(covariant _LiveMapCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.tracking.lastDriverLocation !=
            widget.tracking.lastDriverLocation ||
        oldWidget.tracking.shippingAddress != widget.tracking.shippingAddress) {
      _frame();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _frame() async {
    final controller = _controller;
    if (controller == null) return;
    final driver = _driverPoint;
    final destination = _destination;
    if (driver == null && destination == null) {
      await controller.animateCamera(CameraUpdate.newLatLngZoom(_center, 12));
      return;
    }
    if (driver == null || destination == null) {
      await controller.animateCamera(
        CameraUpdate.newLatLngZoom(driver ?? destination!, 15),
      );
      return;
    }
    if ((driver.latitude - destination.latitude).abs() < 0.0002 &&
        (driver.longitude - destination.longitude).abs() < 0.0002) {
      await controller.animateCamera(CameraUpdate.newLatLngZoom(driver, 16));
      return;
    }
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(
        LatLngBounds(
          southwest: LatLng(
            driver.latitude < destination.latitude
                ? driver.latitude
                : destination.latitude,
            driver.longitude < destination.longitude
                ? driver.longitude
                : destination.longitude,
          ),
          northeast: LatLng(
            driver.latitude > destination.latitude
                ? driver.latitude
                : destination.latitude,
            driver.longitude > destination.longitude
                ? driver.longitude
                : destination.longitude,
          ),
        ),
        84,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!AppConstants.googleMapsConfigured || kIsWeb) {
      return _MapFallback(driver: _driverPoint, destination: _destination);
    }
    final driver = _driverPoint;
    final destination = _destination;
    final stale = _driver?.isStale() ?? false;
    final scheme = Theme.of(context).colorScheme;

    return Opacity(
      opacity: stale ? 0.72 : 1,
      child: GoogleMap(
        initialCameraPosition: CameraPosition(
          target: _center,
          zoom: driver != null && destination != null ? 13 : 15,
        ),
        markers: {
          if (driver != null)
            Marker(
              markerId: const MarkerId('courier'),
              position: driver,
              icon: BitmapDescriptor.defaultMarkerWithHue(
                stale ? BitmapDescriptor.hueRose : BitmapDescriptor.hueAzure,
              ),
              infoWindow: const InfoWindow(title: 'Your courier'),
            ),
          if (destination != null)
            Marker(
              markerId: const MarkerId('destination'),
              position: destination,
              icon: BitmapDescriptor.defaultMarkerWithHue(
                BitmapDescriptor.hueGreen,
              ),
              infoWindow: const InfoWindow(title: 'Your delivery destination'),
            ),
        },
        polylines: {
          if (driver != null && destination != null)
            Polyline(
              polylineId: const PolylineId('courier_to_destination'),
              points: [driver, destination],
              color: stale
                  ? scheme.onSurfaceVariant
                  : AppColors.primary.withValues(alpha: 0.9),
              width: 5,
              geodesic: true,
              patterns: [PatternItem.dash(24), PatternItem.gap(12)],
            ),
        },
        myLocationEnabled: false,
        myLocationButtonEnabled: false,
        zoomControlsEnabled: false,
        mapToolbarEnabled: false,
        compassEnabled: true,
        padding: const EdgeInsets.only(top: 72, bottom: 260),
        onMapCreated: (controller) {
          _controller = controller;
          _frame();
        },
      ),
    );
  }
}

class _MapStatusBanner extends StatelessWidget {
  const _MapStatusBanner({required this.tracking});

  final ShopOrderTracking tracking;

  @override
  Widget build(BuildContext context) {
    final location = tracking.lastDriverLocation;
    final live =
        location != null && !location.isStale() && !tracking.isTerminal;
    final label = tracking.isTerminal
        ? tracking.status.toUpperCase()
        : live
        ? 'LIVE COURIER LOCATION'
        : location != null
        ? 'LAST KNOWN LOCATION'
        : 'WAITING FOR COURIER GPS';
    final scheme = Theme.of(context).colorScheme;
    final color = tracking.status == 'delivered'
        ? AppColors.success
        : tracking.isTerminal
        ? scheme.error
        : live
        ? AppColors.success
        : AppColors.warning;

    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: scheme.surface.withValues(alpha: 0.96),
          borderRadius: BorderRadius.circular(22),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.1),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 7),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.45,
                color: scheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryStatusCard extends StatelessWidget {
  const _DeliveryStatusCard({required this.order, required this.tracking});

  final ShopOrder order;
  final ShopOrderTracking tracking;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final location = tracking.lastDriverLocation;
    final address = tracking.shippingAddress ?? order.shippingAddress;
    final destination = address?.hasDeliveryPin == true
        ? DriverLocation(
            latitude: address!.latitude!,
            longitude: address.longitude!,
          )
        : null;
    final remaining = location != null && destination != null
        ? distanceKmBetween(
            location.latitude,
            location.longitude,
            destination.latitude,
            destination.longitude,
          )
        : null;
    final route = order.deliveryDistanceKm;
    final covered = route != null && route > 0 && remaining != null
        ? (route - remaining).clamp(0.0, route)
        : null;
    final driver = tracking.courierDriver;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.darkSurface : Colors.white,
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.3 : 0.14),
            blurRadius: 30,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 38,
              height: 4,
              margin: const EdgeInsets.only(bottom: 14),
              decoration: BoxDecoration(
                color: scheme.outlineVariant,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withValues(alpha: 0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  tracking.isTerminal
                      ? Icons.check_circle_rounded
                      : Icons.two_wheeler_rounded,
                  color: tracking.isTerminal
                      ? AppColors.success
                      : AppColors.primary,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _title,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      remaining != null
                          ? '≈ ${formatDistanceKm(remaining)} from your delivery pin'
                          : _subtitle,
                      style: TextStyle(
                        fontSize: 12.5,
                        height: 1.35,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (covered != null && route != null) ...[
            const SizedBox(height: 14),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: (covered / route).clamp(0.0, 1.0),
                minHeight: 5,
                color: AppColors.primary,
                backgroundColor: scheme.outlineVariant.withValues(alpha: 0.45),
              ),
            ),
            const SizedBox(height: 5),
            Text(
              '${formatDistanceKm(covered)} of ${formatDistanceKm(route)} covered',
              style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
            ),
          ],
          if (driver != null) ...[
            const SizedBox(height: 14),
            Divider(height: 1, color: scheme.outlineVariant),
            const SizedBox(height: 12),
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: AppColors.primaryTint,
                  child: const Icon(
                    Icons.person_rounded,
                    color: AppColors.primary,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        driver.name,
                        style: const TextStyle(fontWeight: FontWeight.w800),
                      ),
                      Text(
                        [
                          if (driver.vehicleLabel.isNotEmpty)
                            driver.vehicleLabel,
                          if (driver.phoneMasked?.isNotEmpty == true)
                            driver.phoneMasked!,
                        ].join(' · '),
                        style: TextStyle(
                          fontSize: 12,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Text(
                  'YOUR RIDER',
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 0.5,
                    color: AppColors.primary,
                  ),
                ),
              ],
            ),
          ],
          if (address != null && address.summary.isNotEmpty) ...[
            const SizedBox(height: 13),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.location_on_rounded,
                  size: 18,
                  color: AppColors.primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    address.summary,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.35,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (!tracking.isTerminal) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(
                  Icons.autorenew_rounded,
                  size: 13,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Text(
                  'Updates automatically every 8 seconds',
                  style: TextStyle(
                    fontSize: 10.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  String get _title {
    if (tracking.status == 'delivered') return 'Delivered';
    if (tracking.status == 'cancelled') return 'Delivery cancelled';
    if (tracking.lastDriverLocation != null) return 'Your rider is on the way';
    if (tracking.events.any((event) => event.status == 'out_for_delivery') ||
        const {
          'out_for_delivery',
          'picked_up',
          'shipped',
        }.contains(tracking.status)) {
      return 'Out for delivery';
    }
    if (tracking.courierDriver != null) return 'Your rider is assigned';
    return 'Preparing your delivery';
  }

  String get _subtitle {
    final location = tracking.lastDriverLocation;
    if (location != null) {
      final freshness = location.freshnessLabel();
      return freshness.isEmpty
          ? 'Latest courier position received.'
          : freshness;
    }
    if (tracking.isTerminal) return 'This delivery is complete.';
    return 'The courier pin appears here as soon as the rider shares GPS. '
        'You can keep this screen open.';
  }
}

class _MapFallback extends StatelessWidget {
  const _MapFallback({this.driver, this.destination});

  final LatLng? driver;
  final LatLng? destination;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final point = driver ?? destination;
    return Container(
      color: scheme.surfaceContainerHighest.withValues(alpha: 0.45),
      alignment: Alignment.center,
      padding: const EdgeInsets.fromLTRB(24, 70, 24, 300),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.map_outlined, size: 42, color: scheme.onSurfaceVariant),
          const SizedBox(height: 10),
          Text(
            point == null
                ? 'The delivery map is waiting for a destination or courier fix.'
                : '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontWeight: FontWeight.w700,
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
