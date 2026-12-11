import 'package:flutter_test/flutter_test.dart';
import 'package:lidapay_app/features/dashboard/data/dashboard_models.dart';
import 'package:lidapay_app/features/history/widgets/receipt_builder.dart';

/// Unit tests for the receipt builder and the Transaction items parsing
/// that feeds it. Covers:
/// • TransactionItem.fromJson (tolerant field mapping)
/// • Transaction.fromApiJson → items / shopOrderMetadata extraction
/// • ReceiptBuilder shop, airtime, data, and generic formatting
void main() {
  // ─── TransactionItem.fromJson ──────────────────────────────────────

  group('TransactionItem.fromJson', () {
    test('parses canonical keys', () {
      final item = TransactionItem.fromJson({
        'name': 'Rice 5kg',
        'quantity': 2,
        'price': 45.0,
        'sku': 'RICE-5KG',
        'imageUrl': 'https://example.com/rice.jpg',
      });
      expect(item.name, 'Rice 5kg');
      expect(item.quantity, 2);
      expect(item.price, 45.0);
      expect(item.sku, 'RICE-5KG');
      expect(item.imageAsset, 'https://example.com/rice.jpg');
      expect(item.lineTotal, 90.0);
    });

    test('falls back to alternate key spellings', () {
      final item = TransactionItem.fromJson({
        'productName': 'Cooking Oil',
        'qty': 1,
        'unitPrice': '32.5',
        'productSku': 'OIL-1L',
      });
      expect(item.name, 'Cooking Oil');
      expect(item.quantity, 1);
      expect(item.price, 32.5);
      expect(item.sku, 'OIL-1L');
    });

    test('defaults to "Item" and quantity 1 when keys are missing', () {
      final item = TransactionItem.fromJson({});
      expect(item.name, 'Item');
      expect(item.quantity, 1);
      expect(item.price, 0.0);
      expect(item.lineTotal, 0.0);
    });
  });

  // ─── Transaction.fromApiJson items parsing ─────────────────────────

  group('Transaction.fromApiJson — items', () {
    test('parses items array from shop order payload', () {
      final t = Transaction.fromApiJson({
        '_id': 'ord_1',
        'orderNumber': 'LPS12345',
        'transType': 'SHOP_ORDER',
        'status': 'COMPLETED',
        'total': 150.0,
        'currency': 'GHS',
        'createdAt': '2026-10-14T09:30:00.000Z',
        'items': [
          {'name': 'Rice 5kg', 'quantity': 2, 'price': 45.0},
          {'name': 'Cooking Oil', 'quantity': 1, 'price': 60.0},
        ],
      });
      expect(t.items, isNotNull);
      expect(t.items!.length, 2);
      expect(t.items![0].name, 'Rice 5kg');
      expect(t.items![0].lineTotal, 90.0);
      expect(t.items![1].name, 'Cooking Oil');
      expect(t.items![1].lineTotal, 60.0);
      expect(t.shopOrderMetadata, isNotNull);
    });

    test('items is null when payload has no items array', () {
      final t = Transaction.fromApiJson({
        '_id': 'tx_1',
        'transId': 'TRX-100',
        'transType': 'AIRTIME',
        'status': 'SUCCESS',
        'amount': 10,
        'currency': 'GHS',
        'createdAt': '2026-10-14T09:30:00.000Z',
      });
      expect(t.items, isNull);
      expect(t.shopOrderMetadata, isNull);
    });

    test('shopOrderMetadata is set when orderNumber is present', () {
      final t = Transaction.fromApiJson({
        '_id': 'ord_2',
        'orderNumber': 'LPS99999',
        'transType': 'SHOP_ORDER',
        'status': 'PENDING',
        'total': 50.0,
        'currency': 'GHS',
        'createdAt': '2026-10-14T09:30:00.000Z',
      });
      expect(t.shopOrderMetadata, isNotNull);
      expect(t.shopOrderMetadata!['orderNumber'], 'LPS99999');
    });
  });

  // ─── ReceiptBuilder ────────────────────────────────────────────────

  group('ReceiptBuilder', () {
    final shopTx = Transaction(
      id: 'ord_1',
      reference: 'LPS12345',
      type: TransactionType.shopOrder,
      status: TransactionStatus.success,
      amount: 150.0,
      currency: 'GHS',
      createdAt: DateTime.parse('2026-10-14T09:30:00.000Z'),
      counterparty: 'Lidapay Shop',
      description: 'Shop order',
      isCredit: false,
      items: const [
        TransactionItem(name: 'Rice 5kg', quantity: 2, price: 45.0),
        TransactionItem(name: 'Cooking Oil', quantity: 1, price: 60.0),
      ],
      shopOrderMetadata: const {
        'shippingAddress': '123 Independence Ave, Accra',
        'paymentMethod': 'MoMo',
      },
    );

    test('buildShopReceipt contains items and totals', () {
      final receipt = ReceiptBuilder.buildShopReceipt(
        shopTx,
        userPhone: '233244588584',
      );
      expect(receipt, contains('SHOP ORDER RECEIPT'));
      expect(receipt, contains('LPS12345'));
      expect(receipt, contains('Rice 5kg'));
      expect(receipt, contains('Cooking Oil'));
      expect(receipt, contains('2 ×'));
      expect(receipt, contains('Subtotal'));
      expect(receipt, contains('DELIVERY ADDRESS'));
      expect(receipt, contains('123 Independence Ave, Accra'));
      expect(receipt, contains('PAID FROM'));
      expect(receipt, contains('233244588584'));
      expect(receipt, contains('COMPLETED'));
      expect(receipt, contains('Payment:  MoMo'));
      expect(receipt, contains('Thank you for using Lidapay'));
    });

    test('buildAirtimeReceipt contains phone and amount', () {
      final airtimeTx = Transaction(
        id: 'tx_airtime',
        reference: 'TRX-AIR-1',
        type: TransactionType.airtime,
        status: TransactionStatus.success,
        amount: 10.0,
        currency: 'GHS',
        createdAt: DateTime.parse('2026-10-14T09:30:00.000Z'),
        counterparty: '233501234567',
        description: 'MTN',
      );
      final receipt = ReceiptBuilder.buildAirtimeReceipt(
        airtimeTx,
        userPhone: '233244588584',
      );
      expect(receipt, contains('AIRTIME RECEIPT'));
      expect(receipt, contains('TRX-AIR-1'));
      expect(receipt, contains('233501234567'));
      expect(receipt, contains('MTN'));
      expect(receipt, contains('PAID FROM'));
      expect(receipt, contains('233244588584'));
    });

    test('buildDataReceipt contains phone and bundle', () {
      final dataTx = Transaction(
        id: 'tx_data',
        reference: 'TRX-DATA-1',
        type: TransactionType.data,
        status: TransactionStatus.success,
        amount: 25.0,
        currency: 'GHS',
        createdAt: DateTime.parse('2026-10-14T09:30:00.000Z'),
        counterparty: '233201234567',
        description: 'Telecel 5GB',
      );
      final receipt = ReceiptBuilder.buildDataReceipt(
        dataTx,
        userPhone: '233244588584',
      );
      expect(receipt, contains('DATA BUNDLE RECEIPT'));
      expect(receipt, contains('TRX-DATA-1'));
      expect(receipt, contains('233201234567'));
      expect(receipt, contains('Telecel 5GB'));
    });

    test('build dispatches to correct builder by type', () {
      final generic = ReceiptBuilder.build(
        Transaction(
          id: 'tx_other',
          reference: 'TRX-OTHER',
          type: TransactionType.other,
          status: TransactionStatus.success,
          amount: 100.0,
          currency: 'GHS',
          createdAt: DateTime.now(),
        ),
      );
      expect(generic, contains('LIDAPAY RECEIPT'));
      expect(generic, contains('TRX-OTHER'));
    });

    test('build dispatches shop orders to shop receipt', () {
      final receipt = ReceiptBuilder.build(shopTx);
      expect(receipt, contains('SHOP ORDER RECEIPT'));
      expect(receipt, contains('Rice 5kg'));
    });

    test('shop receipt without items shows total only', () {
      final noItemsTx = Transaction(
        id: 'ord_no_items',
        reference: 'LPS00001',
        type: TransactionType.shopOrder,
        status: TransactionStatus.success,
        amount: 75.0,
        currency: 'GHS',
        createdAt: DateTime.now(),
      );
      final receipt = ReceiptBuilder.buildShopReceipt(noItemsTx);
      expect(receipt, contains('TOTAL'));
      expect(receipt, contains('75.00'));
    });

    test('shop receipt includes delivery fee when present', () {
      final txWithDelivery = Transaction(
        id: 'ord_del',
        reference: 'LPS00002',
        type: TransactionType.shopOrder,
        status: TransactionStatus.success,
        amount: 160.0,
        currency: 'GHS',
        createdAt: DateTime.now(),
        items: const [
          TransactionItem(name: 'Widget', quantity: 1, price: 150.0),
        ],
        shopOrderMetadata: const {'deliveryFee': 10.0},
      );
      final receipt = ReceiptBuilder.buildShopReceipt(txWithDelivery);
      expect(receipt, contains('Delivery'));
      expect(receipt, contains('10.00'));
    });
  });
}
