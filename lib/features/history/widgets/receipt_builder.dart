import 'package:intl/intl.dart';

import '../../dashboard/data/dashboard_models.dart';
import '../../../core/utils/formatters.dart';

/// Builds plain-text receipts for sharing via [Share.share] or email.
///
/// Each receipt is a self-contained, human-readable block of text with a
/// header, line items (for shop orders), totals, and a footer. The format
/// is deliberately simple so it renders well in SMS, WhatsApp, email, or
/// any share target.
class ReceiptBuilder {
  ReceiptBuilder._();

  static final _dateFmt = DateFormat('dd MMM yyyy, hh:mm a');

  // ─── Public API ─────────────────────────────────────────────────────

  /// Dispatches to the right receipt builder based on [transaction.type].
  static String build(Transaction transaction, {String? userPhone}) {
    return switch (transaction.type) {
      TransactionType.shopOrder => buildShopReceipt(
        transaction,
        userPhone: userPhone,
      ),
      TransactionType.airtime => buildAirtimeReceipt(
        transaction,
        userPhone: userPhone,
      ),
      TransactionType.data => buildDataReceipt(
        transaction,
        userPhone: userPhone,
      ),
      _ => buildGenericReceipt(transaction, userPhone: userPhone),
    };
  }

  /// Full shop receipt with items, totals, and delivery address.
  static String buildShopReceipt(Transaction transaction, {String? userPhone}) {
    final buf = StringBuffer();
    _header(buf, 'SHOP ORDER RECEIPT', transaction);

    // Order info
    final meta = transaction.shopOrderMetadata ?? <String, dynamic>{};
    _section(buf, 'ORDER DETAILS');
    _row(buf, 'Order', transaction.reference);
    _row(buf, 'Date', _formatDate(transaction.createdAt));
    _row(buf, 'Status', _statusLabel(transaction.status));
    final paymentMethod = _stringFromMeta(meta, const [
      'paymentMethod',
      'paymentMode',
      'paymentType',
    ]);
    if (paymentMethod != null) _row(buf, 'Payment', paymentMethod);

    buf.writeln();

    // Line items
    final items = transaction.items ?? const <TransactionItem>[];
    if (items.isNotEmpty) {
      _section(buf, 'ITEMS');
      for (final item in items) {
        buf.writeln('  ${item.name}');
        buf.writeln(
          '    ${item.quantity} × ${Formatters.money(item.price, transaction.currency)}'
          '  =  ${Formatters.money(item.lineTotal, transaction.currency)}',
        );
        if (item.sku != null && item.sku!.isNotEmpty) {
          buf.writeln('    SKU: ${item.sku}');
        }
      }
      buf.writeln();

      // Totals
      final subtotal = items.fold<double>(
        0,
        (sum, item) => sum + item.lineTotal,
      );
      _section(buf, 'SUMMARY');
      _row(buf, 'Subtotal', Formatters.money(subtotal, transaction.currency));

      // Delivery fee from metadata if available
      final deliveryFee = _numFromMeta(meta, const [
        'deliveryFee',
        'shippingFee',
        'deliveryCharge',
        'shippingCost',
      ]);
      if (deliveryFee != null && deliveryFee > 0) {
        _row(
          buf,
          'Delivery',
          Formatters.money(deliveryFee, transaction.currency),
        );
        _row(
          buf,
          'Total',
          Formatters.money(subtotal + deliveryFee, transaction.currency),
        );
      } else {
        _row(
          buf,
          'Total',
          Formatters.money(transaction.amount, transaction.currency),
        );
      }
      buf.writeln();
    } else {
      // No items parsed — fall back to the transaction amount.
      _section(buf, 'TOTAL');
      _row(
        buf,
        'Amount',
        Formatters.money(transaction.amount, transaction.currency),
      );
      buf.writeln();
    }

    // Delivery address
    final address = _extractDeliveryAddress(meta);
    if (address != null) {
      _section(buf, 'DELIVERY ADDRESS');
      buf.writeln('  $address');
      buf.writeln();
    }

    // Payer
    if (userPhone != null && userPhone.isNotEmpty) {
      _section(buf, 'PAID FROM');
      buf.writeln('  $userPhone (Lidapay Wallet)');
      buf.writeln();
    }

    _footer(buf, transaction);
    return buf.toString();
  }

  /// Airtime top-up receipt — phone, network, amount.
  static String buildAirtimeReceipt(
    Transaction transaction, {
    String? userPhone,
  }) {
    final buf = StringBuffer();
    _header(buf, 'AIRTIME RECEIPT', transaction);

    _section(buf, 'DETAILS');
    _row(buf, 'Reference', transaction.reference);
    _row(buf, 'Date', _formatDate(transaction.createdAt));
    _row(buf, 'Status', _statusLabel(transaction.status));
    if (transaction.counterparty != null &&
        transaction.counterparty!.isNotEmpty) {
      _row(buf, 'Phone', transaction.counterparty!);
    }
    _row(
      buf,
      'Amount',
      Formatters.money(transaction.amount, transaction.currency),
    );
    if (transaction.description.isNotEmpty) {
      _row(buf, 'Network', transaction.description);
    }
    buf.writeln();

    if (userPhone != null && userPhone.isNotEmpty) {
      _section(buf, 'PAID FROM');
      buf.writeln('  $userPhone (Lidapay Wallet)');
      buf.writeln();
    }

    _footer(buf, transaction);
    return buf.toString();
  }

  /// Data bundle receipt — phone, bundle details.
  static String buildDataReceipt(Transaction transaction, {String? userPhone}) {
    final buf = StringBuffer();
    _header(buf, 'DATA BUNDLE RECEIPT', transaction);

    _section(buf, 'DETAILS');
    _row(buf, 'Reference', transaction.reference);
    _row(buf, 'Date', _formatDate(transaction.createdAt));
    _row(buf, 'Status', _statusLabel(transaction.status));
    if (transaction.counterparty != null &&
        transaction.counterparty!.isNotEmpty) {
      _row(buf, 'Phone', transaction.counterparty!);
    }
    _row(
      buf,
      'Amount',
      Formatters.money(transaction.amount, transaction.currency),
    );
    if (transaction.description.isNotEmpty) {
      _row(buf, 'Bundle', transaction.description);
    }
    buf.writeln();

    if (userPhone != null && userPhone.isNotEmpty) {
      _section(buf, 'PAID FROM');
      buf.writeln('  $userPhone (Lidapay Wallet)');
      buf.writeln();
    }

    _footer(buf, transaction);
    return buf.toString();
  }

  /// Generic receipt for any other transaction type.
  static String buildGenericReceipt(
    Transaction transaction, {
    String? userPhone,
  }) {
    final buf = StringBuffer();
    _header(buf, 'LIDAPAY RECEIPT', transaction);

    _section(buf, 'DETAILS');
    _row(buf, 'Type', transaction.type.label);
    _row(buf, 'Reference', transaction.reference);
    _row(buf, 'Date', _formatDate(transaction.createdAt));
    _row(buf, 'Status', _statusLabel(transaction.status));
    _row(
      buf,
      'Amount',
      Formatters.money(transaction.amount, transaction.currency),
    );
    if (transaction.counterparty != null &&
        transaction.counterparty!.isNotEmpty) {
      _row(buf, 'Party', transaction.counterparty!);
    }
    if (transaction.description.isNotEmpty) {
      _row(buf, 'Note', transaction.description);
    }
    buf.writeln();

    if (userPhone != null && userPhone.isNotEmpty) {
      _section(buf, 'PAID FROM');
      buf.writeln('  $userPhone (Lidapay Wallet)');
      buf.writeln();
    }

    _footer(buf, transaction);
    return buf.toString();
  }

  // ─── Formatting helpers ─────────────────────────────────────────────

  static void _header(StringBuffer buf, String title, Transaction tx) {
    buf.writeln('═══════════════════════════════');
    buf.writeln('         LIDAPAY');
    buf.writeln('    $title');
    buf.writeln('═══════════════════════════════');
    buf.writeln();
  }

  static void _section(StringBuffer buf, String title) {
    buf.writeln('── $title ──');
  }

  static void _row(StringBuffer buf, String label, String value) {
    buf.writeln('  $label:  $value');
  }

  static void _footer(StringBuffer buf, Transaction tx) {
    buf.writeln('═══════════════════════════════');
    buf.writeln('Thank you for using Lidapay');
    buf.writeln('Support: support@lidapay.com');
    buf.writeln('═══════════════════════════════');
  }

  static String _formatDate(DateTime dt) => _dateFmt.format(dt.toLocal());

  static String _statusLabel(TransactionStatus status) => switch (status) {
    TransactionStatus.success => 'COMPLETED',
    TransactionStatus.pending => 'PENDING',
    TransactionStatus.failed => 'FAILED',
  };

  /// Reads a delivery address string from the shop order metadata.
  static String? _extractDeliveryAddress(Map<String, dynamic> meta) {
    if (meta.isEmpty) return null;

    // The checkout stores the address under `shippingAddress` as either a
    // nested object or a pre-formatted string.
    final raw = meta['shippingAddress'];
    if (raw is String && raw.trim().isNotEmpty) return raw.trim();
    if (raw is Map) {
      final parts = <String>[];
      for (final key in [
        'street',
        'addressLine1',
        'city',
        'region',
        'state',
        'country',
      ]) {
        final v = raw[key]?.toString().trim();
        if (v != null && v.isNotEmpty) parts.add(v);
      }
      if (parts.isNotEmpty) return parts.join(', ');
    }

    // Fallback: look for flat address fields at the top level.
    for (final key in ['deliveryAddress', 'address', 'addressLine1']) {
      final v = meta[key]?.toString().trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return null;
  }

  static String? _stringFromMeta(Map<String, dynamic> meta, List<String> keys) {
    for (final key in keys) {
      final v = meta[key]?.toString().trim();
      if (v != null && v.isNotEmpty) return v;
    }
    return null;
  }

  static double? _numFromMeta(Map<String, dynamic> meta, List<String> keys) {
    for (final key in keys) {
      final raw = meta[key];
      if (raw is num) return raw.toDouble();
      if (raw is String) return double.tryParse(raw);
    }
    return null;
  }
}
