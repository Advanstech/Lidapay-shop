import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/location/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/geo_distance.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';

/// Confirmed drop-off coordinates plus the best-effort address at that point.
/// The address fills empty checkout fields; anything the customer typed wins.
typedef DeliveryPin = ({
  double latitude,
  double longitude,
  UserGeoLocation? address,
});

/// Opens the map-first delivery destination picker.
Future<DeliveryPin?> showDeliveryPinPicker({
  required BuildContext context,
  double? initialLatitude,
  double? initialLongitude,
}) {
  return Navigator.of(context).push<DeliveryPin>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => DeliveryPinPickerScreen(
        initialLatitude: initialLatitude,
        initialLongitude: initialLongitude,
      ),
    ),
  );
}

class DeliveryPinPickerScreen extends ConsumerStatefulWidget {
  const DeliveryPinPickerScreen({
    super.key,
    this.initialLatitude,
    this.initialLongitude,
  });

  final double? initialLatitude;
  final double? initialLongitude;

  @override
  ConsumerState<DeliveryPinPickerScreen> createState() =>
      _DeliveryPinPickerScreenState();
}

class _DeliveryPinPickerScreenState
    extends ConsumerState<DeliveryPinPickerScreen> {
  GoogleMapController? _controller;
  late LatLng _pin;
  LatLng? _myLocation;
  UserGeoLocation? _address;
  bool _hasInitialPin = false;
  bool _locating = false;
  bool _moving = false;
  bool _resolvingAddress = false;
  bool _confirming = false;
  bool _searching = false;
  bool _searchAttempted = false;
  int _addressRequest = 0;
  List<UserGeoLocation> _searchResults = const [];

  final _searchController = TextEditingController();
  final _latController = TextEditingController();
  final _lngController = TextEditingController();

  bool get _mapsReady => AppConstants.googleMapsConfigured && !kIsWeb;

  LatLng get _fallbackCenter => LatLng(
    UserGeoLocation.fallback.latitude,
    UserGeoLocation.fallback.longitude,
  );

  double? get _distanceFromMe {
    final me = _myLocation;
    if (me == null) return null;
    return distanceKmBetween(
      me.latitude,
      me.longitude,
      _pin.latitude,
      _pin.longitude,
    );
  }

  @override
  void initState() {
    super.initState();
    final lat = widget.initialLatitude;
    final lng = widget.initialLongitude;
    _hasInitialPin = lat != null && lng != null;
    _pin = _hasInitialPin ? LatLng(lat!, lng!) : _fallbackCenter;
    _syncCoordinateFields();
    _locateSilently();
  }

  @override
  void dispose() {
    _addressRequest++;
    _controller?.dispose();
    _searchController.dispose();
    _latController.dispose();
    _lngController.dispose();
    super.dispose();
  }

  void _syncCoordinateFields() {
    _latController.text = _pin.latitude.toStringAsFixed(6);
    _lngController.text = _pin.longitude.toStringAsFixed(6);
  }

  /// Reuses the checkout's recent device fix without another permission prompt.
  Future<void> _locateSilently() async {
    final geo = await ref
        .read(locationServiceProvider)
        .getCurrentLocation(promptPermission: false);
    if (!mounted || geo == null) return;
    final point = LatLng(geo.latitude, geo.longitude);
    setState(() {
      _myLocation = point;
      if (!_hasInitialPin) {
        _pin = point;
        _address = geo;
        _syncCoordinateFields();
      }
    });
    _animateTo(_pin);
  }

  Future<void> _useMyLocation() async {
    if (_locating) return;
    setState(() => _locating = true);
    final geo = await ref
        .read(locationServiceProvider)
        .getCurrentLocation(promptPermission: true, allowCached: false);
    if (!mounted) return;
    setState(() => _locating = false);
    if (geo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Location unavailable. Search for a place or move the pin manually.',
          ),
        ),
      );
      return;
    }
    final point = LatLng(geo.latitude, geo.longitude);
    _addressRequest++;
    setState(() {
      _myLocation = point;
      _pin = point;
      _address = geo;
      _moving = false;
      _resolvingAddress = false;
      _syncCoordinateFields();
    });
    FocusScope.of(context).unfocus();
    _animateTo(point);
  }

  void _animateTo(LatLng point) {
    _controller?.animateCamera(CameraUpdate.newLatLngZoom(point, 17));
  }

  void _selectPoint(LatLng point) {
    _addressRequest++;
    setState(() {
      _pin = point;
      _address = null;
      _moving = false;
      _searchResults = const [];
      _searchAttempted = false;
      _syncCoordinateFields();
    });
    FocusScope.of(context).unfocus();
    _animateTo(point);
    _describePin();
  }

  void _selectPlace(UserGeoLocation place) {
    _addressRequest++;
    setState(() {
      _pin = LatLng(place.latitude, place.longitude);
      _address = place;
      _moving = false;
      _resolvingAddress = false;
      _searchResults = const [];
      _searchAttempted = false;
      _syncCoordinateFields();
    });
    FocusScope.of(context).unfocus();
    _animateTo(_pin);
  }

  Future<void> _describePin() async {
    if (!_mapsReady && _address != null) return;
    final request = ++_addressRequest;
    final point = _pin;
    setState(() => _resolvingAddress = true);
    final address = await ref
        .read(locationServiceProvider)
        .describeLocation(point.latitude, point.longitude);
    if (!mounted || request != _addressRequest || point != _pin) return;
    setState(() {
      _address = address;
      _resolvingAddress = false;
    });
  }

  Future<void> _search() async {
    final query = _searchController.text.trim();
    if (query.length < 2 || _searching) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _searchAttempted = true;
      _searchResults = const [];
    });
    final results = await ref.read(locationServiceProvider).searchPlaces(query);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _searchResults = results;
    });
  }

  void _clearSearch() {
    _searchController.clear();
    setState(() {
      _searchResults = const [];
      _searchAttempted = false;
    });
  }

  Future<void> _confirm() async {
    if (_confirming) return;
    setState(() => _confirming = true);
    final point = _pin;
    final address =
        _address ??
        await ref
            .read(locationServiceProvider)
            .describeLocation(point.latitude, point.longitude);
    if (!mounted) return;
    Navigator.of(context).pop((
      latitude: point.latitude,
      longitude: point.longitude,
      address: address,
    ));
  }

  void _applyManualCoords() {
    final lat = double.tryParse(_latController.text.trim());
    final lng = double.tryParse(_lngController.text.trim());
    if (lat == null ||
        lng == null ||
        lat < -90 ||
        lat > 90 ||
        lng < -180 ||
        lng > 180) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid latitude and longitude.')),
      );
      return;
    }
    _selectPoint(LatLng(lat, lng));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      backgroundColor: isDark
          ? AppColors.darkScaffold
          : AppColors.lightScaffold,
      appBar: AppBar(
        backgroundColor: scheme.surface,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Delivery location',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
            ),
            Text(
              'Pin the exact gate or drop-off point',
              style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w500),
            ),
          ],
        ),
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: _mapsReady ? _map() : _fallback(scheme),
                  ),
                  Positioned(
                    top: 12,
                    left: 16,
                    right: 16,
                    child: _searchField(scheme),
                  ),
                  if (_searching ||
                      _searchResults.isNotEmpty ||
                      (_searchAttempted && _searchResults.isEmpty))
                    Positioned(
                      top: 76,
                      left: 16,
                      right: 16,
                      child: _searchResultsCard(scheme),
                    ),
                  if (_mapsReady) ...[
                    IgnorePointer(
                      child: Align(
                        alignment: Alignment.center,
                        child: Transform.translate(
                          offset: const Offset(0, -36),
                          child: const _CenterPin(),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 16,
                      bottom: 18,
                      child: _LocationButton(
                        locating: _locating,
                        onPressed: _useMyLocation,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            _bottomBar(scheme),
          ],
        ),
      ),
    );
  }

  Widget _map() {
    final me = _myLocation;
    return GoogleMap(
      initialCameraPosition: CameraPosition(target: _pin, zoom: 16),
      onMapCreated: (controller) {
        _controller = controller;
        _animateTo(_pin);
        if (_address == null) _describePin();
      },
      onTap: _selectPoint,
      onCameraMoveStarted: () {
        _addressRequest++;
        FocusScope.of(context).unfocus();
        setState(() {
          _moving = true;
          _resolvingAddress = false;
          _searchResults = const [];
          _searchAttempted = false;
        });
      },
      onCameraMove: (position) => _pin = position.target,
      onCameraIdle: () {
        if (!mounted) return;
        setState(() {
          _moving = false;
          _address = null;
          _syncCoordinateFields();
        });
        _describePin();
      },
      markers: {
        if (me != null)
          Marker(
            markerId: const MarkerId('me'),
            position: me,
            icon: BitmapDescriptor.defaultMarkerWithHue(
              BitmapDescriptor.hueAzure,
            ),
            infoWindow: const InfoWindow(title: 'Your current location'),
          ),
      },
      myLocationButtonEnabled: false,
      myLocationEnabled: false,
      zoomControlsEnabled: false,
      mapToolbarEnabled: false,
      compassEnabled: true,
      padding: const EdgeInsets.only(top: 82, bottom: 20),
    );
  }

  Widget _searchField(ColorScheme scheme) {
    return Material(
      color: scheme.surface,
      elevation: 5,
      shadowColor: Colors.black.withValues(alpha: 0.16),
      borderRadius: BorderRadius.circular(17),
      child: TextField(
        controller: _searchController,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _search(),
        decoration: InputDecoration(
          hintText: 'Search a place, street or landmark',
          hintStyle: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant),
          prefixIcon: const Icon(
            Icons.search_rounded,
            color: AppColors.primary,
          ),
          suffixIcon: _searching
              ? const Padding(
                  padding: EdgeInsets.all(15),
                  child: SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                )
              : _searchController.text.isNotEmpty
              ? IconButton(
                  tooltip: 'Clear search',
                  onPressed: _clearSearch,
                  icon: const Icon(Icons.close_rounded),
                )
              : IconButton(
                  tooltip: 'Search places',
                  onPressed: _search,
                  icon: const Icon(Icons.arrow_forward_rounded),
                ),
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 15,
          ),
        ),
        onChanged: (_) => setState(() {}),
      ),
    );
  }

  Widget _searchResultsCard(ColorScheme scheme) {
    return Material(
      color: scheme.surface,
      elevation: 8,
      shadowColor: Colors.black.withValues(alpha: 0.18),
      borderRadius: BorderRadius.circular(17),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 270),
        child: _searching
            ? const Padding(
                padding: EdgeInsets.all(20),
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                    SizedBox(width: 12),
                    Text('Finding places…'),
                  ],
                ),
              )
            : _searchResults.isEmpty
            ? Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'No matching place found. Try a nearby landmark or a more specific address.',
                  style: TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              )
            : ListView.separated(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(vertical: 6),
                itemCount: _searchResults.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  indent: 50,
                  color: scheme.outlineVariant,
                ),
                itemBuilder: (context, index) {
                  final place = _searchResults[index];
                  final secondary = [
                    place.city,
                    place.region,
                    place.country,
                  ].where((part) => part?.trim().isNotEmpty == true).join(', ');
                  return ListTile(
                    dense: true,
                    onTap: () => _selectPlace(place),
                    leading: Container(
                      width: 34,
                      height: 34,
                      decoration: BoxDecoration(
                        color: AppColors.primaryTint,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.place_outlined,
                        size: 19,
                        color: AppColors.primary,
                      ),
                    ),
                    title: Text(
                      place.addressLine ?? place.displayLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    subtitle: Text(
                      secondary.isEmpty
                          ? '${place.latitude.toStringAsFixed(5)}, ${place.longitude.toStringAsFixed(5)}'
                          : secondary,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 11.5),
                    ),
                  );
                },
              ),
      ),
    );
  }

  Widget _fallback(ColorScheme scheme) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 86, 20, 20),
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.4),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.map_outlined,
                size: 28,
                color: scheme.onSurfaceVariant,
              ),
              const SizedBox(height: 10),
              const Text(
                'Choose your drop-off point',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              Text(
                'Search above, use your current location, or enter precise coordinates. The map will be available on your device.',
                style: TextStyle(
                  fontSize: 12.5,
                  height: 1.4,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        OutlinedButton.icon(
          onPressed: _locating ? null : _useMyLocation,
          icon: _locating
              ? const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : const Icon(Icons.my_location_rounded, size: 18),
          label: const Text('Use my current location'),
        ),
        const SizedBox(height: 18),
        AppTextField(
          controller: _latController,
          label: 'Latitude',
          hint: '5.603700',
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onFieldSubmitted: (_) => _applyManualCoords(),
        ),
        const SizedBox(height: 14),
        AppTextField(
          controller: _lngController,
          label: 'Longitude',
          hint: '-0.187000',
          keyboardType: const TextInputType.numberWithOptions(
            decimal: true,
            signed: true,
          ),
          onFieldSubmitted: (_) => _applyManualCoords(),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          onPressed: _applyManualCoords,
          icon: const Icon(Icons.place_outlined, size: 18),
          label: const Text('Use these coordinates'),
        ),
      ],
    );
  }

  Widget _bottomBar(ColorScheme scheme) {
    final address = _address;
    final distance = _distanceFromMe;
    final title = _moving
        ? 'Move the map to adjust your pin'
        : _resolvingAddress
        ? 'Finding this address…'
        : address?.displayLabel.isNotEmpty == true
        ? address!.displayLabel
        : 'Delivery pin selected';
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 15, 20, 16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 24,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primaryTint,
                  shape: BoxShape.circle,
                ),
                child: _resolvingAddress
                    ? const Padding(
                        padding: EdgeInsets.all(10),
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(
                        Icons.location_on_rounded,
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
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 1.35,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_pin.latitude.toStringAsFixed(5)}, ${_pin.longitude.toStringAsFixed(5)}'
                      '${distance == null ? '' : ' · ≈ ${formatDistanceKm(distance)} away'}',
                      style: TextStyle(
                        fontSize: 11,
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 13),
          AppButton(
            label: 'Confirm delivery pin',
            loading: _confirming,
            icon: const Icon(
              Icons.check_rounded,
              color: Colors.white,
              size: 19,
            ),
            onPressed: _confirm,
          ),
        ],
      ),
    );
  }
}

class _CenterPin extends StatelessWidget {
  const _CenterPin();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.16),
                blurRadius: 10,
              ),
            ],
          ),
          child: const Text(
            'Deliver here',
            style: TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w900,
            ),
          ),
        ),
        const SizedBox(height: 3),
        const Icon(
          Icons.location_on_rounded,
          size: 48,
          color: AppColors.primary,
          shadows: [Shadow(color: Colors.black26, blurRadius: 7)],
        ),
      ],
    );
  }
}

class _LocationButton extends StatelessWidget {
  const _LocationButton({required this.locating, required this.onPressed});

  final bool locating;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surface,
      shape: const CircleBorder(),
      elevation: 5,
      child: IconButton(
        tooltip: 'Use my current location',
        onPressed: locating ? null : onPressed,
        iconSize: 24,
        padding: const EdgeInsets.all(14),
        icon: locating
            ? const SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(Icons.my_location_rounded, color: AppColors.primary),
      ),
    );
  }
}
