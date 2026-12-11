import 'dart:math' as math;

/// Great-circle distance between two coordinates, in kilometres.
///
/// Used only for on-screen context ("≈ 2.4 km to your pin") — never for
/// pricing. Delivery fees come from the server quote/order payload.
double distanceKmBetween(
  double fromLatitude,
  double fromLongitude,
  double toLatitude,
  double toLongitude,
) {
  const earthRadiusKm = 6371.0088;
  final dLat = _radians(toLatitude - fromLatitude);
  final dLon = _radians(toLongitude - fromLongitude);
  final a =
      math.sin(dLat / 2) * math.sin(dLat / 2) +
      math.cos(_radians(fromLatitude)) *
          math.cos(_radians(toLatitude)) *
          math.sin(dLon / 2) *
          math.sin(dLon / 2);
  return earthRadiusKm * 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
}

double _radians(double degrees) => degrees * math.pi / 180;

/// Compact distance label: metres under 1 km, one decimal under 10 km,
/// whole kilometres beyond that ("450 m", "2.4 km", "12 km").
String formatDistanceKm(double km) {
  if (km.isNaN || km.isInfinite) return '';
  if (km < 1) return '${(km * 1000).round()} m';
  if (km < 10) return '${km.toStringAsFixed(1)} km';
  return '${km.round()} km';
}
