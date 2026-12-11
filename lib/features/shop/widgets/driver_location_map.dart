import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/geo_distance.dart';
import '../data/shop_models.dart';

/// Live courier driver pin for the order tracking card.
///
/// Renders a Google Map centered on `lastDriverLocation` while the order is
/// in transit. When the order's shipping address carries the customer's
/// drop-off pin, that destination is drawn too — with a dashed connector and
/// the remaining/covered distance, so the customer can read progress without
/// leaving the sheet.
///
/// When no Maps key is configured (or on web, where the native plugin isn't
/// wired) it degrades to a coordinates card so the tracking screen still
/// shows the freshest fix the partner has sent.
class DriverLocationMap extends StatefulWidget {
  const DriverLocationMap({
    super.key,
    required this.location,
    this.destination,
    this.routeDistanceKm,
  });

  final DriverLocation location;

  /// Customer drop-off pin from the order's shipping address, when the
  /// backend shared it.
  final DriverLocation? destination;

  /// Pickup → drop-off driving distance recorded on the order. Used only to
  /// describe progress ("2.4 of 8.6 km covered"); the app never prices a
  /// delivery from distance.
  final double? routeDistanceKm;

  @override
  State<DriverLocationMap> createState() => _DriverLocationMapState();
}

class _DriverLocationMapState extends State<DriverLocationMap> {
  GoogleMapController? _controller;
  LatLng? _shownAt;
  LatLng? _shownDestination;

  LatLng get _target =>
      LatLng(widget.location.latitude, widget.location.longitude);

  LatLng? get _destination {
    final dest = widget.destination;
    if (dest == null) return null;
    return LatLng(dest.latitude, dest.longitude);
  }

  /// Straight-line rider → drop-off at the latest fix.
  double? get _remainingKm {
    final dest = widget.destination;
    if (dest == null) return null;
    return distanceKmBetween(
      widget.location.latitude,
      widget.location.longitude,
      dest.latitude,
      dest.longitude,
    );
  }

  @override
  void initState() {
    super.initState();
    _shownAt = _target;
    _shownDestination = _destination;
  }

  @override
  void didUpdateWidget(DriverLocationMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final next = _target;
    final nextDestination = _destination;
    final moved =
        _shownAt == null ||
        (_shownAt!.latitude - next.latitude).abs() > 0.00001 ||
        (_shownAt!.longitude - next.longitude).abs() > 0.00001;
    final destinationChanged = _shownDestination != nextDestination;
    if (!moved && !destinationChanged) return;
    _shownAt = next;
    _shownDestination = nextDestination;
    final controller = _controller;
    if (controller != null) _frame(controller);
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  /// Keeps both ends of the trip visible instead of re-centering on the rider
  /// (which would drop the drop-off pin off-screen as the rider closes in).
  Future<void> _frame(GoogleMapController controller) async {
    final target = _target;
    final destination = _destination;
    if (destination == null) {
      await controller.animateCamera(CameraUpdate.newLatLngZoom(target, 15));
      return;
    }
    final bounds = LatLngBounds(
      southwest: LatLng(
        target.latitude < destination.latitude
            ? target.latitude
            : destination.latitude,
        target.longitude < destination.longitude
            ? target.longitude
            : destination.longitude,
      ),
      northeast: LatLng(
        target.latitude > destination.latitude
            ? target.latitude
            : destination.latitude,
        target.longitude > destination.longitude
            ? target.longitude
            : destination.longitude,
      ),
    );
    await controller.animateCamera(
      CameraUpdate.newLatLngBounds(bounds, 56),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final loc = widget.location;
    final freshness = loc.freshnessLabel();
    // A fix older than ~2 minutes is no longer live: the courier's device has
    // stopped reporting, so the pin greys out instead of implying movement.
    final stale = loc.isStale();
    final accent = stale ? scheme.onSurfaceVariant : AppColors.primary;
    final remaining = _remainingKm;
    final route = widget.routeDistanceKm;
    final covered = (route != null && route > 0 && remaining != null)
        ? (route - remaining).clamp(0.0, route)
        : null;

    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.4)),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 180,
            width: double.infinity,
            child: Opacity(
              opacity: stale ? 0.6 : 1,
              child: _mapBody(scheme, stale: stale),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      stale
                          ? Icons.location_off_outlined
                          : Icons.local_shipping_outlined,
                      size: 15,
                      color: accent,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        stale
                            ? 'Driver position may be out of date'
                            : 'Driver is en route',
                        style: theme.textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: stale ? scheme.onSurfaceVariant : null,
                        ),
                      ),
                    ),
                    if (freshness.isNotEmpty)
                      Flexible(
                        child: Text(
                          freshness,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.end,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                  ],
                ),
                if (remaining != null) ...[
                  const SizedBox(height: 5),
                  Wrap(
                    spacing: 4,
                    runSpacing: 2,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Icon(
                        Icons.route_rounded,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                      Text(
                        '≈ ${formatDistanceKm(remaining)} to your pin',
                        style: theme.textTheme.labelSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: scheme.onSurface,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      if (covered != null && route != null)
                        Text(
                          '· ${formatDistanceKm(covered)} of '
                          '${formatDistanceKm(route)} covered',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                  if (covered != null && route != null && route > 0) ...[
                    const SizedBox(height: 7),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: (covered / route).clamp(0.0, 1.0),
                        minHeight: 4,
                        backgroundColor: scheme.outlineVariant.withValues(
                          alpha: 0.45,
                        ),
                        color: accent,
                      ),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mapBody(ColorScheme scheme, {bool stale = false}) {
    final target = _target;
    final destination = _destination;
    if (!AppConstants.googleMapsConfigured || kIsWeb) {
      return _coordsFallback(scheme, target);
    }
    return GoogleMap(
      initialCameraPosition: CameraPosition(
        target: target,
        zoom: destination == null ? 15 : 13,
      ),
      markers: {
        Marker(
          markerId: const MarkerId('driver'),
          position: target,
          icon: BitmapDescriptor.defaultMarkerWithHue(
            stale ? BitmapDescriptor.hueRose : BitmapDescriptor.hueAzure,
          ),
          infoWindow: const InfoWindow(title: 'Courier driver'),
        ),
        if (destination != null)
          Marker(
            markerId: const MarkerId('destination'),
            position: destination,
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueGreen,
            ),
            infoWindow: const InfoWindow(title: 'Your delivery pin'),
          ),
      },
      polylines: {
        if (destination != null)
          Polyline(
            polylineId: const PolylineId('rider_to_pin'),
            points: [target, destination],
            color: stale
                ? scheme.onSurfaceVariant
                : AppColors.primary.withValues(alpha: 0.85),
            width: 4,
            geodesic: true,
            patterns: [PatternItem.dash(22), PatternItem.gap(12)],
          ),
      },
      myLocationButtonEnabled: false,
      myLocationEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      compassEnabled: false,
      onMapCreated: (controller) {
        _controller = controller;
        _frame(controller);
      },
    );
  }

  Widget _coordsFallback(ColorScheme scheme, LatLng target) {
    final remaining = _remainingKm;
    return Container(
      color: scheme.surface,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(16),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.map_outlined, size: 28, color: scheme.onSurfaceVariant),
          const SizedBox(height: 8),
          Text(
            '${target.latitude.toStringAsFixed(5)}, '
            '${target.longitude.toStringAsFixed(5)}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w700,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            remaining != null
                ? 'Live driver position · ≈ ${formatDistanceKm(remaining)} '
                      'to your pin'
                : 'Live driver position',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.labelSmall
                ?.copyWith(color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
