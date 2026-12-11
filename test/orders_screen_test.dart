import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lidapay_app/core/theme/app_theme.dart';
import 'package:lidapay_app/features/shop/data/mock_shop_repository.dart';
import 'package:lidapay_app/features/shop/data/shop_models.dart';
import 'package:lidapay_app/features/shop/providers.dart';
import 'package:lidapay_app/features/shop/screens/orders_screen.dart';

void main() {
  Widget buildTestableScreen({
    required MockShopRepository repository,
    String? initialOrderId,
  }) {
    return ProviderScope(
      overrides: [shopRepositoryProvider.overrideWithValue(repository)],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: OrdersScreen(initialOrderId: initialOrderId),
      ),
    );
  }

  testWidgets('OrdersScreen displays list of orders with items and status', (
    tester,
  ) async {
    final repo = MockShopRepository();
    await tester.pumpWidget(buildTestableScreen(repository: repo));
    await tester.pumpAndSettle();

    expect(find.text('My Orders'), findsOneWidget);
    expect(find.textContaining('ORD-'), findsWidgets);
    expect(find.textContaining('GH₵'), findsWidgets);
  });

  testWidgets('Tapping Track Order opens live tracking timeline sheet', (
    tester,
  ) async {
    final repo = MockShopRepository();
    await tester.pumpWidget(buildTestableScreen(repository: repo));
    await tester.pumpAndSettle();

    final trackBtn = find.text('Track order').first;
    expect(trackBtn, findsOneWidget);

    await tester.tap(trackBtn);
    await tester.pumpAndSettle();

    expect(find.text('Delivery Tracking'), findsOneWidget);
    expect(find.textContaining('GHP-TRACK'), findsOneWidget);
    expect(find.text('Package arrived at destination hub'), findsOneWidget);
  });

  testWidgets('Tracking sheet shows the rider card and proof of delivery', (
    tester,
  ) async {
    final repo = MockShopRepository();
    await tester.pumpWidget(buildTestableScreen(repository: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Track order').first);
    await tester.pumpAndSettle();

    // `courierDriver` arrives with `driver_assigned` and stays masked.
    expect(find.text('YOUR RIDER'), findsOneWidget);
    expect(find.textContaining('King Nabla'), findsOneWidget);
    // The delivered row carries the handover confirmation.
    expect(find.textContaining('Delivered to Ama Mensah'), findsOneWidget);
  });

  testWidgets('Out for Delivery opens the live courier and destination map', (
    tester,
  ) async {
    final repo = MockShopRepository();
    await tester.pumpWidget(buildTestableScreen(repository: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Track order').first);
    await tester.pumpAndSettle();

    expect(find.text('Track delivery on map'), findsOneWidget);
    expect(find.text('View live map'), findsOneWidget);
    await tester.ensureVisible(find.text('View live map'));
    await tester.tap(find.text('View live map'));
    await tester.pumpAndSettle();

    expect(find.text('Live delivery'), findsOneWidget);
    expect(find.text('LIVE COURIER LOCATION'), findsOneWidget);
    expect(find.text('Your rider is on the way'), findsOneWidget);
    expect(find.textContaining('6 Tanbu Lane, East Legon'), findsOneWidget);

    // Close both routes before draining the tracking poll.
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Delivery Tracking'));
    await tester.drag(find.text('Delivery Tracking'), const Offset(0, 480));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
  });

  testWidgets('pulling the tracking drawer down dismisses it', (tester) async {
    final repo = MockShopRepository();
    await tester.pumpWidget(buildTestableScreen(repository: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Track order').first);
    await tester.pumpAndSettle();
    expect(find.text('Delivery Tracking'), findsOneWidget);

    // The timeline is a scroll view — the pull has to reach the sheet itself.
    await tester.drag(find.text('Delivery Tracking'), const Offset(0, 480));
    await tester.pumpAndSettle();

    expect(find.text('Delivery Tracking'), findsNothing);

    // Drain the tracking poll's in-flight interval so no timer outlives the
    // test once the sheet (and its provider) is gone.
    await tester.pump(const Duration(seconds: 9));
    await tester.pumpAndSettle();
  });

  testWidgets('Orders can be cancelled with confirmation dialog', (
    tester,
  ) async {
    final repo = MockShopRepository();
    await tester.pumpWidget(buildTestableScreen(repository: repo));
    await tester.pumpAndSettle();

    final cancelBtn = find.text('Cancel Order');
    if (cancelBtn.evaluate().isNotEmpty) {
      await tester.tap(cancelBtn.first);
      await tester.pumpAndSettle();

      expect(find.text('Cancel this order?'), findsOneWidget);
      await tester.tap(find.text('Confirm Cancel'));
      await tester.pumpAndSettle();

      expect(find.text('Order cancelled'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
    }
  });

  testWidgets('Empty orders state displays proper message and action', (
    tester,
  ) async {
    final customRepo = _EmptyMockShopRepository();
    await tester.pumpWidget(buildTestableScreen(repository: customRepo));
    await tester.pumpAndSettle();

    expect(find.text('No orders yet'), findsOneWidget);
    expect(find.text('Explore Shop'), findsOneWidget);
  });

  testWidgets(
    'initialOrderId automatically opens matching order detail sheet',
    (tester) async {
      final repo = MockShopRepository();
      await tester.pumpWidget(
        buildTestableScreen(repository: repo, initialOrderId: 'ord_demo_1'),
      );
      await tester.pumpAndSettle();

      expect(find.text('Delivery Tracking'), findsOneWidget);
      expect(find.textContaining('GHP-TRACK'), findsOneWidget);
    },
  );
}

class _EmptyMockShopRepository extends MockShopRepository {
  @override
  Future<List<ShopOrder>> getOrders({int page = 1, int limit = 20}) async => [];
}
