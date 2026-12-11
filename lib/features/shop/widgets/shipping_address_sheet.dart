import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/location/location_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/validators.dart';
import '../../../core/widgets/app_button.dart';
import '../../../core/widgets/app_text_field.dart';
import '../../auth/data/auth_models.dart';
import '../data/shop_models.dart';
import 'delivery_pin_screen.dart';

/// Collects the `shippingAddress` the shop checkout contract requires.
/// The backend only accepts the postal/contact fields below — no GPS
/// coordinates, courier objects or extra keys are sent. Returns null when
/// the customer dismisses the sheet.
///
/// The sheet opens by locating the customer: the device fix becomes the
/// delivery pin and the reverse-geocoded address fills every field they have
/// not typed yet, so the map is an optional refinement rather than a step
/// they must complete before paying.
Future<ShippingAddress?> showShippingAddressSheet({
  required BuildContext context,
  UserProfile? user,
  ShippingAddress? initial,
}) {
  return showModalBottomSheet<ShippingAddress>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _ShippingAddressSheet(user: user, initial: initial),
  );
}

/// Where the current pin came from — drives the one-line status on the
/// location card so the customer knows what they are about to send.
enum _PinSource { saved, device, map }

class _ShippingAddressSheet extends ConsumerStatefulWidget {
  const _ShippingAddressSheet({required this.user, this.initial});

  final UserProfile? user;
  final ShippingAddress? initial;

  @override
  ConsumerState<_ShippingAddressSheet> createState() =>
      _ShippingAddressSheetState();
}

class _ShippingAddressSheetState extends ConsumerState<_ShippingAddressSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _fullName = TextEditingController(
    text: widget.initial?.fullName ?? widget.user?.fullName ?? '',
  );
  late final _phone = TextEditingController(
    text: widget.initial?.phone ?? widget.user?.phoneNumber ?? '',
  );
  late final _email = TextEditingController(
    text: widget.initial?.email ?? widget.user?.email ?? '',
  );
  late final _addressLine1 = TextEditingController(
    text: widget.initial?.addressLine1 ?? widget.user?.street ?? '',
  );
  late final _addressLine2 = TextEditingController(
    text: widget.initial?.addressLine2 ?? '',
  );
  late final _city = TextEditingController(
    text: widget.initial?.city ?? widget.user?.city ?? '',
  );
  late final _region = TextEditingController(
    text:
        widget.initial?.region ??
        ((widget.user?.region.isNotEmpty ?? false)
            ? widget.user!.region
            : 'Greater Accra'),
  );
  late final _country = TextEditingController(
    text:
        widget.initial?.country ??
        ((widget.user?.country.isNotEmpty ?? false)
            ? widget.user!.country
            : 'Ghana'),
  );
  late final _postalCode = TextEditingController(
    text: widget.initial?.postalCode ?? widget.user?.digitalAddress ?? '',
  );
  late final _instructions = TextEditingController(
    text: widget.initial?.deliveryInstructions ?? '',
  );

  /// Customer delivery-pin coordinates. When the device grant is available
  /// the fix fills this in on open, so checkout always carries a pin the
  /// customer did not have to place by hand; placing or moving it on the map
  /// stays optional.
  DeliveryPin? _pin;
  _PinSource? _pinSource;

  /// True while the automatic location pass runs — the pin card shows
  /// progress instead of asking for input.
  bool _locating = false;

  /// Soft note when the fix is unavailable. It never blocks checkout: the
  /// postal address alone is a valid destination.
  String? _locationNote;

  @override
  void initState() {
    super.initState();
    final lat = widget.initial?.latitude ?? widget.user?.latitude;
    final lng = widget.initial?.longitude ?? widget.user?.longitude;
    if (lat != null && lng != null) {
      _pin = (latitude: lat, longitude: lng, address: null);
      _pinSource = _PinSource.saved;
    }
    // Locate as soon as the sheet opens: by the time the customer has read
    // the form, the pin and the empty address fields are already resolved.
    // Only ask for permission when there is nothing to deliver to yet — a
    // returning customer with a saved pin or a known street is not
    // interrupted by a dialog they don't need.
    final hasDestination = _pin != null || _addressLine1.text.trim().isNotEmpty;
    unawaited(_locate(promptPermission: !hasDestination));
  }

  /// One pass that resolves where the customer is and what that address is.
  /// Never throws — a denied permission or dead GPS falls back to typing.
  Future<void> _locate({
    bool promptPermission = true,
    bool allowCached = true,
  }) async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _locationNote = null;
    });
    final geo = await ref
        .read(locationServiceProvider)
        .getCurrentLocation(
          promptPermission: promptPermission,
          allowCached: allowCached,
        );
    if (!mounted) return;
    setState(() {
      _locating = false;
      if (geo == null) {
        _locationNote =
            'Could not read your location — the address is enough, or tap '
            'above to drop a pin on the map.';
        return;
      }
      _applyGeo(geo);
    });
  }

  /// Applies a fix to the form. Must run inside `setState`.
  void _applyGeo(UserGeoLocation geo) {
    // A pin the customer already chose (saved, or placed on the map) is their
    // own decision — only an empty pin takes the device position.
    if (_pin == null) {
      _pin = (latitude: geo.latitude, longitude: geo.longitude, address: geo);
      _pinSource = _PinSource.device;
    }
    // Fill only what is still blank — typed or profile values are kept.
    _fillIfEmpty(_addressLine1, geo.addressLine);
    _fillIfEmpty(_city, geo.city);
    _fillIfEmpty(_region, geo.region);
    _fillIfEmpty(_country, geo.country);
  }

  void _fillIfEmpty(TextEditingController controller, String? value) {
    final text = value?.trim() ?? '';
    if (text.isEmpty || controller.text.trim().isNotEmpty) return;
    controller.text = text;
  }

  @override
  void dispose() {
    for (final c in [
      _fullName,
      _phone,
      _email,
      _addressLine1,
      _addressLine2,
      _city,
      _region,
      _country,
      _postalCode,
      _instructions,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickPin() async {
    final pin = await showDeliveryPinPicker(
      context: context,
      initialLatitude: _pin?.latitude,
      initialLongitude: _pin?.longitude,
    );
    if (pin == null || !mounted) return;
    setState(() {
      _pin = pin;
      _pinSource = _PinSource.map;
      _locationNote = null;
      final address = pin.address;
      if (address != null) {
        _fillIfEmpty(_addressLine1, address.addressLine);
        _fillIfEmpty(_city, address.city);
        _fillIfEmpty(_region, address.region);
        _fillIfEmpty(_country, address.country);
      }
    });
  }

  void _submit() {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop(
      ShippingAddress(
        fullName: _fullName.text.trim(),
        phone: _phone.text.trim(),
        email: _email.text.trim(),
        addressLine1: _addressLine1.text.trim(),
        addressLine2: _addressLine2.text.trim(),
        city: _city.text.trim(),
        region: _region.text.trim(),
        country: _country.text.trim(),
        postalCode: _postalCode.text.trim(),
        deliveryInstructions: _instructions.text.trim(),
        latitude: _pin?.latitude,
        longitude: _pin?.longitude,
      ),
    );
  }

  /// Delivery-pin card. The pin is a confirmation, not a gate: it arrives
  /// filled from the device fix and tapping it opens the map to adjust.
  Widget _locationSection(ColorScheme scheme) {
    final pin = _pin;
    final hasPin = pin != null;
    final suffix = switch (_pinSource) {
      _PinSource.device => 'from your device',
      _PinSource.map => 'set on map',
      _PinSource.saved => 'saved',
      null => '',
    };
    final addressLabel = pin?.address?.displayLabel ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          // Tapping stays live while the fix is in flight: the map is a
          // refinement, never something the customer must wait for.
          onTap: _pickPin,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: hasPin
                  ? AppColors.primaryTint.withValues(alpha: 0.5)
                  : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: hasPin
                    ? AppColors.primary.withValues(alpha: 0.35)
                    : scheme.outlineVariant.withValues(alpha: 0.5),
              ),
            ),
            child: Row(
              children: [
                if (_locating)
                  const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.2),
                  )
                else
                  Icon(
                    hasPin
                        ? Icons.place_rounded
                        : Icons.add_location_alt_rounded,
                    size: 22,
                    color: hasPin ? AppColors.primary : scheme.onSurfaceVariant,
                  ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _locating
                            ? 'Finding your location…'
                            : hasPin
                            ? 'Delivery pin ready'
                            : 'Delivery pin (optional)',
                        style: Theme.of(context).textTheme.labelLarge
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _locating
                            ? 'Using your GPS so the courier can find you.'
                            : hasPin
                            ? '${addressLabel.isNotEmpty ? addressLabel : '${pin.latitude.toStringAsFixed(5)}, ${pin.longitude.toStringAsFixed(5)}'}'
                                  ' · $suffix — tap to adjust'
                            : 'Your address is enough — a pin gets the '
                                  'courier to your gate faster.',
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Icon(
                  hasPin ? Icons.tune_rounded : Icons.chevron_right_rounded,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
        if (!_locating && !hasPin)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: TextButton.icon(
              onPressed: () => _locate(allowCached: false),
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              icon: const Icon(Icons.my_location_rounded, size: 16),
              label: const Text('Use my current location'),
            ),
          ),
        if (_locationNote != null)
          Padding(
            padding: const EdgeInsets.only(top: 6, left: 4),
            child: Text(
              _locationNote!,
              style: Theme.of(context).textTheme.labelSmall
                  ?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        decoration: BoxDecoration(
          color: isDark ? AppColors.darkSurface : Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 28),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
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
                  'Delivery Address',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 2),
                Text(
                  'Where should the shop deliver this order?',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 14),
                // Location first: the fix lands while the customer reads the
                // form, and the address below fills itself in.
                _locationSection(scheme),
                const SizedBox(height: 16),
                AppTextField(
                  controller: _fullName,
                  label: 'Recipient full name',
                  validator: (v) => Validators.required(v, 'Full name'),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _phone,
                  label: 'Contact phone',
                  hint: '0244123456',
                  keyboardType: TextInputType.phone,
                  maxLength: 16,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[\d+]')),
                  ],
                  validator: Validators.internationalPhone,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _addressLine1,
                  label: 'Street address / House No.',
                  hint: '12 Osu Avenue, near Total Station',
                  validator: (v) => Validators.required(v, 'Street address'),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _addressLine2,
                  label: 'Apartment / Landmark (optional)',
                  hint: 'Flat 4B',
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _city,
                        label: 'City / Town',
                        hint: 'Accra',
                        validator: (v) => Validators.required(v, 'City'),
                        textInputAction: TextInputAction.next,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        controller: _region,
                        label: 'Region',
                        hint: 'Greater Accra',
                        validator: (v) => Validators.required(v, 'Region'),
                        textInputAction: TextInputAction.next,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: AppTextField(
                        controller: _postalCode,
                        label: 'Digital / Postal address (optional)',
                        hint: 'GA-184-4521',
                        textInputAction: TextInputAction.next,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AppTextField(
                        controller: _country,
                        label: 'Country',
                        validator: (v) => Validators.required(v, 'Country'),
                        textInputAction: TextInputAction.next,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _email,
                  label: 'Email (optional)',
                  hint: 'you@example.com',
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? null : Validators.email(v),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  controller: _instructions,
                  label: 'Delivery instructions (optional)',
                  hint: 'Call when you arrive',
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _submit(),
                ),
                const SizedBox(height: 22),
                AppButton(
                  label: 'Review & Continue',
                  icon: const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 18,
                  ),
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
