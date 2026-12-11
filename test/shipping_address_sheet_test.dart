import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidapay_app/core/location/location_service.dart';
import 'package:lidapay_app/core/widgets/app_button.dart';
import 'package:lidapay_app/features/shop/data/shop_models.dart';
import 'package:lidapay_app/features/shop/widgets/delivery_pin_screen.dart';
import 'package:lidapay_app/features/shop/widgets/shipping_address_sheet.dart';

import 'helpers/mock_app.dart';

/// The destination the customer has not typed yet — only the contact details
/// come from the saved address.
const _initial = ShippingAddress(
  fullName: 'Ama Mensah',
  phone: '0244588584',
  addressLine1: '',
  city: '',
  region: '',
  country: 'Ghana',
);

const _fix = UserGeoLocation(
  latitude: 5.5567,
  longitude: -0.1969,
  city: 'Accra',
  region: 'Greater Accra',
  country: 'Ghana',
  addressLine: '6 Tanbu Lane, East Legon',
);

ShippingAddress? _submitted;

Future<void> _openSheet(WidgetTester tester, LocationService location) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [locationServiceProvider.overrideWithValue(location)],
      child: MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => Center(
              child: AppButton(
                label: 'Open',
                onPressed: () async {
                  _submitted = await showShippingAddressSheet(
                    context: context,
                    initial: _initial,
                  );
                },
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('Open'));
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => _submitted = null);

  testWidgets('the device fix becomes the pin and fills the blank address', (
    tester,
  ) async {
    final location = FakeLocationService(_fix);
    await _openSheet(tester, location);

    // One lookup, no map round-trip.
    expect(location.calls, 1);
    expect(find.text('Delivery pin ready'), findsOneWidget);
    expect(find.textContaining('from your device'), findsOneWidget);

    // The blank destination fields were reverse-geocoded in place.
    expect(
      find
          .widgetWithText(TextFormField, '6 Tanbu Lane, East Legon')
          .evaluate()
          .isNotEmpty,
      isTrue,
    );
    expect(
      find.widgetWithText(TextFormField, 'Accra').evaluate().isNotEmpty,
      isTrue,
    );

    // Nothing left to type: the form validates and carries the pin.
    await tester.ensureVisible(find.text('Review & Continue'));
    await tester.tap(find.text('Review & Continue'));
    await tester.pumpAndSettle();

    expect(_submitted, isNotNull);
    expect(_submitted!.latitude, _fix.latitude);
    expect(_submitted!.longitude, _fix.longitude);
    expect(_submitted!.addressLine1, '6 Tanbu Lane, East Legon');
    expect(_submitted!.city, 'Accra');
  });

  testWidgets('a denied fix leaves the pin optional, never blocking checkout', (
    tester,
  ) async {
    await _openSheet(tester, FakeLocationService());

    expect(find.text('Delivery pin (optional)'), findsOneWidget);
    expect(find.textContaining('Could not read your location'), findsOneWidget);

    // The address alone gets the order through.
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(2), '12 Osu Avenue');
    await tester.enterText(fields.at(4), 'Accra');
    await tester.enterText(fields.at(5), 'Greater Accra');
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Review & Continue'));
    await tester.tap(find.text('Review & Continue'));
    await tester.pumpAndSettle();

    expect(_submitted, isNotNull);
    expect(_submitted!.addressLine1, '12 Osu Avenue');
    expect(_submitted!.hasDeliveryPin, isFalse);
  });

  testWidgets('a pin placed on the map wins over the device fix', (
    tester,
  ) async {
    await _openSheet(tester, FakeLocationService(_fix));
    expect(find.text('Delivery pin ready'), findsOneWidget);

    await tester.tap(find.text('Delivery pin ready'));
    await tester.pumpAndSettle();

    // No Maps key in the test host: the picker offers manual coordinates.
    final pinFields = find.descendant(
      of: find.byType(DeliveryPinPickerScreen),
      matching: find.byType(TextFormField),
    );
    await tester.enterText(pinFields.at(0), '5.6500');
    await tester.enterText(pinFields.at(1), '-0.1200');
    await tester.drag(
      find.descendant(
        of: find.byType(DeliveryPinPickerScreen),
        matching: find.byType(ListView),
      ),
      const Offset(0, -320),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Use these coordinates'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm delivery pin'));
    await tester.pumpAndSettle();

    expect(find.textContaining('set on map'), findsOneWidget);

    await tester.ensureVisible(find.text('Review & Continue'));
    await tester.tap(find.text('Review & Continue'));
    await tester.pumpAndSettle();

    expect(_submitted, isNotNull);
    expect(_submitted!.latitude, 5.65);
    expect(_submitted!.longitude, -0.12);
  });

  testWidgets(
    'a searched place supplies both the pin and blank address fields',
    (tester) async {
      final location = FakeLocationService()
        ..searchResults = const [
          UserGeoLocation(
            latitude: 5.6148,
            longitude: -0.2058,
            city: 'Accra',
            region: 'Greater Accra',
            country: 'Ghana',
            addressLine: 'Oxford Street, Osu',
          ),
        ];
      await _openSheet(tester, location);

      await tester.tap(find.text('Delivery pin (optional)'));
      await tester.pumpAndSettle();

      final search = find.byWidgetPredicate(
        (widget) =>
            widget is TextField &&
            widget.decoration?.hintText == 'Search a place, street or landmark',
      );
      await tester.enterText(search, 'Oxford Street Osu');
      await tester.testTextInput.receiveAction(TextInputAction.search);
      await tester.pumpAndSettle();

      expect(find.text('Oxford Street, Osu'), findsOneWidget);
      await tester.tap(find.text('Oxford Street, Osu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Confirm delivery pin'));
      await tester.pumpAndSettle();

      expect(find.textContaining('set on map'), findsOneWidget);
      expect(
        find.widgetWithText(TextFormField, 'Oxford Street, Osu'),
        findsOneWidget,
      );
      expect(find.widgetWithText(TextFormField, 'Accra'), findsWidgets);

      await tester.ensureVisible(find.text('Review & Continue'));
      await tester.tap(find.text('Review & Continue'));
      await tester.pumpAndSettle();

      expect(_submitted, isNotNull);
      expect(_submitted!.addressLine1, 'Oxford Street, Osu');
      expect(_submitted!.latitude, 5.6148);
      expect(_submitted!.longitude, -0.2058);
    },
  );
}
