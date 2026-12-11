import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

@immutable
class UserGeoLocation {
  const UserGeoLocation({
    required this.latitude,
    required this.longitude,
    this.country,
    this.countryIsoCode,
    this.city,
    this.region,
    this.addressLine,
  });

  final double latitude;
  final double longitude;
  final String? country;
  final String? countryIsoCode;
  final String? city;
  final String? region;
  final String? addressLine;

  static const fallback = UserGeoLocation(
    latitude: 5.6037,
    longitude: -0.1870,
    country: 'Ghana',
    countryIsoCode: 'GH',
    city: 'Accra',
    region: 'Greater Accra',
    addressLine: 'Accra, Ghana',
  );

  /// Human-readable label for search results and the selected map pin.
  String get displayLabel {
    final seen = <String>{};
    return [addressLine, city, region, country]
        .where((part) {
          final text = part?.trim() ?? '';
          return text.isNotEmpty && seen.add(text.toLowerCase());
        })
        .join(', ');
  }
}

final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

class LocationService {
  /// How long a resolved fix is reused. A checkout session (address sheet,
  /// map picker, retry after a failed quote) happens well inside this window,
  /// so only the first lookup ever pays for GPS + reverse geocoding.
  static const cacheTtl = Duration(minutes: 5);

  UserGeoLocation? _cached;
  DateTime? _cachedAt;
  Future<UserGeoLocation?>? _inFlight;

  /// Requests location with best-effort reverse geocoding.
  ///
  /// Never throws: returns null if permission is denied, GPS is disabled, or
  /// offline. The whole lookup is bounded by [timeout] so a wedged platform
  /// channel (or a fix that never arrives) cannot leave a caller spinning.
  ///
  /// Set [allowCached] to false to force a fresh fix (an explicit "use my
  /// location" action); otherwise a fix younger than [cacheTtl] is returned
  /// without touching the platform. Concurrent callers share one lookup.
  Future<UserGeoLocation?> getCurrentLocation({
    bool promptPermission = true,
    Duration timeout = const Duration(seconds: 20),
    bool allowCached = true,
  }) async {
    if (allowCached && _hasFreshFix) return _cached;

    // The address sheet and the pin picker can ask at the same time — one
    // GPS pass answers both.
    final pending = _inFlight ??= _resolveSafely(
      promptPermission: promptPermission,
    ).whenComplete(() => _inFlight = null);
    try {
      final geo = await pending.timeout(timeout);
      if (geo != null) {
        _cached = geo;
        _cachedAt = DateTime.now();
      }
      return geo;
    } on TimeoutException {
      debugPrint('Location lookup timed out (non-fatal).');
      return null;
    } catch (e) {
      debugPrint('Location lookup failed (non-fatal): $e');
      return null;
    }
  }

  bool get _hasFreshFix {
    final at = _cachedAt;
    if (_cached == null || at == null) return false;
    return DateTime.now().difference(at) < cacheTtl;
  }

  Future<UserGeoLocation?> _resolveSafely({
    required bool promptPermission,
  }) async {
    try {
      return await _resolve(promptPermission: promptPermission);
    } catch (e) {
      debugPrint('Location lookup failed (non-fatal): $e');
      return null;
    }
  }

  Future<UserGeoLocation?> _resolve({required bool promptPermission}) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return null;

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied && promptPermission) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return null;
    }

    final fix = await _bestFix();
    if (fix == null) return null;

    return describeLocation(fix.latitude, fix.longitude);
  }

  /// Describes any confirmed point, not only the device position. Coordinates
  /// are always preserved when the geocoder is offline or has no match.
  Future<UserGeoLocation> describeLocation(
    double latitude,
    double longitude,
  ) async {
    final place = await _placemarkAt(latitude, longitude);
    return _geoFromPlacemark(latitude, longitude, place);
  }

  /// Forward-geocodes a typed place, street or landmark. Reverse-geocoding the
  /// small result set gives each suggestion a useful customer-facing label and
  /// lets a selection fill the checkout address as well as move the map.
  Future<List<UserGeoLocation>> searchPlaces(String query) async {
    final text = query.trim();
    if (text.length < 2) return const [];
    try {
      final locations = await Geocoding()
          .locationFromAddress(text)
          .timeout(const Duration(seconds: 6));
      return await Future.wait(
        locations.take(4).map((location) async {
          final place = await _placemarkAt(
            location.latitude,
            location.longitude,
          );
          return _geoFromPlacemark(
            location.latitude,
            location.longitude,
            place,
          );
        }),
      );
    } catch (e) {
      debugPrint('Place search unavailable (non-fatal): $e');
      return const [];
    }
  }

  UserGeoLocation _geoFromPlacemark(
    double latitude,
    double longitude,
    Placemark? place,
  ) {
    final city = place == null
        ? null
        : place.locality?.isNotEmpty == true
        ? place.locality
        : place.subAdministrativeArea;
    final streetParts = [
      place?.street,
      place?.subLocality,
    ].where((part) => part != null && part.trim().isNotEmpty).toList();
    final addressLine = streetParts.isNotEmpty
        ? streetParts.join(', ')
        : place?.name?.trim().isNotEmpty == true
        ? place!.name
        : city;

    return UserGeoLocation(
      latitude: latitude,
      longitude: longitude,
      country: place?.country,
      countryIsoCode: place?.isoCountryCode?.toUpperCase(),
      city: city,
      region: place?.administrativeArea,
      addressLine: addressLine,
    );
  }

  /// A fresh fix when the radio answers quickly, otherwise the last position
  /// iOS/Android already knows. Indoor and simulator fixes routinely exceed
  /// the fresh-fix budget, and a slightly stale pin still beats an empty form.
  Future<({double latitude, double longitude})?> _bestFix() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 8),
        ),
      ).timeout(const Duration(seconds: 9));
      return (latitude: position.latitude, longitude: position.longitude);
    } catch (e) {
      debugPrint('Fresh fix unavailable (non-fatal), trying last known: $e');
    }
    try {
      final last = await Geolocator.getLastKnownPosition().timeout(
        const Duration(seconds: 2),
      );
      if (last != null) {
        return (latitude: last.latitude, longitude: last.longitude);
      }
    } catch (e) {
      debugPrint('Last known position unavailable (non-fatal): $e');
    }
    return null;
  }

  /// Reverse geocoding is a convenience: a slow or failing geocoder must not
  /// cost the customer the coordinates we already have.
  Future<Placemark?> _placemarkAt(double latitude, double longitude) async {
    try {
      final placemarks = await Geocoding()
          .placemarkFromCoordinates(latitude, longitude)
          .timeout(const Duration(seconds: 4));
      return placemarks.isEmpty ? null : placemarks.first;
    } catch (e) {
      debugPrint('Reverse geocoding error (non-fatal): $e');
      return null;
    }
  }
}
