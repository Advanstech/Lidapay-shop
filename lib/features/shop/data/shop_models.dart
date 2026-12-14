import 'package:equatable/equatable.dart';

import '../../../core/network/api_payload.dart';

/// GET /api/v1/shop/categories — category list from the shop catalog.
class ShopCategory extends Equatable {
  const ShopCategory({
    required this.id,
    required this.name,
    required this.icon,
  });

  final String id;
  final String name;

  /// Material icon key resolved in the UI layer; the API returns a name.
  final String icon;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'icon': icon};

  factory ShopCategory.fromJson(Map<String, dynamic> json) => ShopCategory(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    icon: json['icon']?.toString() ?? 'category',
  );

  @override
  List<Object?> get props => [id, name];
}

/// GET /api/v1/shop/products & /api/v1/shop/products/{id}
class ShopProduct extends Equatable {
  const ShopProduct({
    required this.id,
    required this.name,
    required this.categoryId,
    required this.price,
    required this.currency,
    required this.imageAsset,
    required this.stock,
    required this.rating,
    required this.sold,
    this.oldPrice,
    this.description = '',
    this.isFeatured = false,
    this.images = const [],
    this.brand = '',
    this.partnerName = '',
    this.partnerId,
    this.partnerLocationId,
    this.sku = '',
    this.attributes = const {},
    this.weightKg,
  });

  final String id;
  final String name;
  final String categoryId;

  /// The selling price — `discountPrice` when the product is on sale.
  final double price;

  /// Pre-discount price; null when the product is not on sale.
  final double? oldPrice;
  final String currency;

  /// Primary artwork — a remote URL or a bundled asset path. The widgets pick
  /// the loader from the string, so no reshaping happens upstream.
  final String imageAsset;

  /// Every image the API published (`images[]`), first entry = [imageAsset].
  final List<String> images;
  final String description;
  final int stock;
  final double rating;
  final int sold;
  final bool isFeatured;
  final String brand;

  /// `partnerName` from the spec — the seller shown on the detail page.
  final String partnerName;
  final String? partnerId;
  final String? partnerLocationId;
  final String sku;

  /// Free-form spec attributes (color, storage, size…).
  final Map<String, String> attributes;
  final double? weightKg;

  bool get inStock => stock > 0;

  /// SKU pill on the detail page — prefers the real `sku`, falls back to id.
  String get displaySku => sku.isNotEmpty ? sku : id;

  int get discountPercent => oldPrice == null || oldPrice! <= 0
      ? 0
      : ((1 - price / oldPrice!) * 100).round();

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'categoryId': categoryId,
    'price': price,
    'oldPrice': oldPrice,
    'currency': currency,
    'imageAsset': imageAsset,
    'images': images,
    'description': description,
    'stock': stock,
    'rating': rating,
    'sold': sold,
    'isFeatured': isFeatured,
    'brand': brand,
    'partnerName': partnerName,
    'partnerId': partnerId,
    'partnerLocationId': partnerLocationId,
    'sku': sku,
    'attributes': attributes,
    'weightKg': weightKg,
  };

  factory ShopProduct.fromJson(Map<String, dynamic> json) => ShopProduct(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    categoryId: json['categoryId']?.toString() ?? '',
    price: (json['price'] as num?)?.toDouble() ?? 0,
    oldPrice: (json['oldPrice'] as num?)?.toDouble(),
    currency: json['currency']?.toString() ?? 'GHS',
    imageAsset: json['imageAsset']?.toString() ?? '',
    images:
        (json['images'] as List?)?.map((value) => value.toString()).toList() ??
        const [],
    description: json['description']?.toString() ?? '',
    stock: (json['stock'] as num?)?.toInt() ?? 0,
    rating: (json['rating'] as num?)?.toDouble() ?? 0,
    sold: (json['sold'] as num?)?.toInt() ?? 0,
    isFeatured: json['isFeatured'] == true,
    brand: json['brand']?.toString() ?? '',
    partnerName: json['partnerName']?.toString() ?? '',
    partnerId: json['partnerId']?.toString(),
    partnerLocationId: json['partnerLocationId']?.toString(),
    sku: json['sku']?.toString() ?? '',
    attributes:
        (json['attributes'] as Map?)?.map(
          (key, value) => MapEntry(key.toString(), value.toString()),
        ) ??
        const {},
    weightKg: (json['weightKg'] as num?)?.toDouble(),
  );

  @override
  List<Object?> get props => [id, name, categoryId, price, oldPrice];
}

/// GET /api/v1/shop/cart — cart with computed totals from the server.
class CartItem extends Equatable {
  const CartItem({required this.product, required this.quantity});

  final ShopProduct product;
  final int quantity;

  double get lineTotal => product.price * quantity;

  Map<String, dynamic> toJson() => {
    'product': product.toJson(),
    'quantity': quantity,
  };

  factory CartItem.fromJson(Map<String, dynamic> json) => CartItem(
    product: ShopProduct.fromJson(
      Map<String, dynamic>.from(json['product'] as Map? ?? const {}),
    ),
    quantity: (json['quantity'] as num?)?.toInt() ?? 0,
  );

  @override
  List<Object?> get props => [product.id, quantity];
}

/// `GET /cart` also publishes `itemCount`, `subtotal`, `discount` and `total`
/// at the top level with live prices — when the server supplies them they win
/// over the locally summed line totals, so the UI never recomputes pricing.
class Cart extends Equatable {
  const Cart({
    required this.items,
    int? itemCount,
    double? subtotal,
    double? discount,
    double? total,
  }) : _itemCount = itemCount,
       _subtotal = subtotal,
       _discount = discount,
       _total = total;

  final List<CartItem> items;
  final int? _itemCount;
  final double? _subtotal;
  final double? _discount;
  final double? _total;

  int get itemCount =>
      _itemCount ?? items.fold(0, (sum, item) => sum + item.quantity);

  double get subtotal =>
      _subtotal ?? items.fold(0.0, (sum, item) => sum + item.lineTotal);

  /// Promotion discount the server cart applied (0 when absent).
  double get discount => _discount ?? 0;

  /// What the customer pays before delivery fees.
  double get total => _total ?? subtotal - discount;

  CartItem? itemFor(String productId) {
    for (final item in items) {
      if (item.product.id == productId) return item;
    }
    return null;
  }

  Map<String, dynamic> toJson() => {
    'items': items.map((item) => item.toJson()).toList(),
    'itemCount': _itemCount,
    'subtotal': _subtotal,
    'discount': _discount,
    'total': _total,
  };

  factory Cart.fromJson(Map<String, dynamic> json) => Cart(
    items:
        (json['items'] as List?)
            ?.whereType<Map>()
            .map((item) => CartItem.fromJson(Map<String, dynamic>.from(item)))
            .toList() ??
        const [],
    itemCount: (json['itemCount'] as num?)?.toInt(),
    subtotal: (json['subtotal'] as num?)?.toDouble(),
    discount: (json['discount'] as num?)?.toDouble(),
    total: (json['total'] as num?)?.toDouble(),
  );

  @override
  List<Object?> get props => [items];
}

/// Shipping address per the checkout contract — required by
/// `POST /api/v1/shop/checkout`; the profile does not supply one.
class ShippingAddress extends Equatable {
  const ShippingAddress({
    required this.fullName,
    required this.phone,
    required this.addressLine1,
    required this.city,
    required this.region,
    required this.country,
    this.email = '',
    this.addressLine2 = '',
    this.postalCode = '',
    this.deliveryInstructions = '',
    this.latitude,
    this.longitude,
  });

  final String fullName;
  final String phone;
  final String addressLine1;
  final String city;
  final String region;
  final String country;
  final String email;
  final String addressLine2;
  final String postalCode;
  final String deliveryInstructions;

  /// Optional customer delivery-pin coordinates. Never send one without the
  /// other; when provided the backend computes courier distance from them.
  final double? latitude;
  final double? longitude;

  bool get hasDeliveryPin => latitude != null && longitude != null;

  Map<String, dynamic> toJson() => {
    'fullName': fullName,
    'phone': phone,
    'addressLine1': addressLine1,
    'city': city,
    'region': region,
    'country': country,
    if (email.isNotEmpty) 'email': email,
    if (addressLine2.isNotEmpty) 'addressLine2': addressLine2,
    if (postalCode.isNotEmpty) 'postalCode': postalCode,
    if (deliveryInstructions.isNotEmpty)
      'deliveryInstructions': deliveryInstructions,
    if (hasDeliveryPin) ...{'latitude': latitude, 'longitude': longitude},
  };

  /// The `shippingAddress` object persisted on an order/tracking payload.
  factory ShippingAddress.fromJson(
    Map<String, dynamic> json,
  ) => ShippingAddress(
    fullName: stringField(json, const ['fullName', 'name']) ?? '',
    phone: stringField(json, const ['phone', 'phoneNumber', 'mobile']) ?? '',
    addressLine1:
        stringField(json, const [
          'addressLine1',
          'address',
          'street',
          'line1',
        ]) ??
        '',
    addressLine2: stringField(json, const ['addressLine2', 'line2']) ?? '',
    city: stringField(json, const ['city', 'town']) ?? '',
    region: stringField(json, const ['region', 'state']) ?? '',
    country: stringField(json, const ['country']) ?? '',
    email: stringField(json, const ['email']) ?? '',
    postalCode: stringField(json, const ['postalCode', 'postal', 'zip']) ?? '',
    deliveryInstructions:
        stringField(json, const [
          'deliveryInstructions',
          'instructions',
          'notes',
        ]) ??
        '',
    latitude: numberField(json, const ['latitude', 'lat']),
    longitude: numberField(json, const ['longitude', 'lng', 'lon']),
  );

  /// Single-line form for order summaries and tracking cards.
  String get summary => [
    addressLine1,
    addressLine2,
    city,
    region,
    postalCode,
    country,
  ].where((part) => part.trim().isNotEmpty).join(', ');

  @override
  List<Object?> get props => [fullName, phone, addressLine1, city];
}

class ShopOrderItem extends Equatable {
  const ShopOrderItem({
    required this.productId,
    required this.name,
    required this.price,
    required this.quantity,
    this.imageAsset = '',
    this.sku,
    this.partnerId,
    this.partnerName,
    this.partnerLocationId,
    this.listPrice,
    this.discountAmount,
    this.promotionReference,
    this.weightKg,
  });

  final String productId;
  final String name;
  final double price;
  final int quantity;
  final String imageAsset;
  final String? sku;
  final String? partnerId;
  final String? partnerName;
  final String? partnerLocationId;
  final double? listPrice;
  final double? discountAmount;
  final String? promotionReference;
  final double? weightKg;

  double get lineTotal => price * quantity;

  @override
  List<Object?> get props => [
    productId,
    name,
    price,
    quantity,
    sku,
    partnerId,
    partnerLocationId,
  ];
}

/// POST /api/v1/shop/checkout — the pending order the Advansis payment then
/// settles via `shopOrderNumber`. `paymentStatus`/`status` come from the
/// order lifecycle `pending → paid → processing → shipped → delivered`.
class ShopOrder extends Equatable {
  const ShopOrder({
    required this.id,
    required this.reference,
    required this.itemCount,
    required this.total,
    required this.currency,
    required this.placedAt,
    this.paymentStatus = 'pending',
    this.status = 'pending',
    this.items = const [],
    this.shippingAddress,
    this.carrier,
    this.trackingNumber,
    this.subtotal,
    this.discount,
    this.deliveryFee,
    this.deliveryDistanceKm,
    this.deliveryDistanceSource,
    this.paymentMethod,
    this.deliveryUpdates = const [],
  });

  final String id;
  final String reference;
  final int itemCount;
  final double total;
  final String currency;
  final DateTime placedAt;
  final String paymentStatus;
  final String status;
  final List<ShopOrderItem> items;
  final ShippingAddress? shippingAddress;
  final String? carrier;
  final String? trackingNumber;

  /// Server totals from the checkout/order payload — the cart subtotal
  /// before promotions and fees.
  final double? subtotal;
  final double? discount;
  final double? deliveryFee;
  final double? deliveryDistanceKm;
  final String? deliveryDistanceSource;

  /// `momo` | `card` | `wallet` as recorded at checkout.
  final String? paymentMethod;

  /// The order's `deliveryUpdates[]` timeline (same shape as the tracking
  /// endpoint) when the order payload includes it.
  final List<TrackingTimelineEvent> deliveryUpdates;

  bool get canBeCancelled =>
      status == 'pending' || status == 'processing' || status == 'created';

  @override
  List<Object?> get props => [
    id,
    reference,
    total,
    placedAt,
    status,
    paymentStatus,
  ];
}

/// One row of `deliveryUpdates[]`. The courier contract makes `message` and
/// `location` optional — real partner events frequently carry neither — so
/// [title] always resolves to a customer-facing label and never leaves a
/// blank row in the timeline.
class TrackingTimelineEvent extends Equatable {
  const TrackingTimelineEvent({
    required this.status,
    this.message = '',
    this.location,
    this.timestamp,
    this.recipientName,
    this.handoverMethod,
  });

  final String status;
  final String message;
  final String? location;
  final DateTime? timestamp;

  /// Proof-of-delivery fields the courier attaches to the final `delivered`
  /// entry (e.g. "Ama Mensah" / "household_member").
  final String? recipientName;
  final String? handoverMethod;

  /// Label rendered in place of the partner's (often absent) message.
  String get title => trackingStatusLabel(status);

  /// Partner message, kept only when it says more than the label does.
  String? get detail {
    final text = message.trim();
    if (text.isEmpty || text == title) return null;
    return text;
  }

  /// Proof-of-delivery line for the completed order, when the courier
  /// reported who received it and how.
  String? get proofOfDelivery {
    if (status.toLowerCase() != 'delivered') return null;
    final name = recipientName?.trim();
    final handover = handoverMethod?.trim();
    final hasName = name != null && name.isNotEmpty;
    final hasHandover = handover != null && handover.isNotEmpty;
    if (!hasName && !hasHandover) return null;
    final who = hasName ? 'Delivered to $name' : 'Delivered';
    if (!hasHandover) return who;
    return '$who · ${_lowerFirst(handoverLabel(handover))}';
  }

  /// Exception states the timeline renders with a warning accent.
  bool get isWarning => const {
    'delivery_exception',
    'failed_delivery',
    'payment_failed',
    'cancelled',
    'refunded',
  }.contains(status.toLowerCase());

  @override
  List<Object?> get props => [
    status,
    message,
    location,
    timestamp,
    recipientName,
    handoverMethod,
  ];
}

String _lowerFirst(String text) =>
    text.isEmpty ? text : '${text[0].toLowerCase()}${text.substring(1)}';

/// Customer-facing label for a `deliveryUpdates[].status` value.
String trackingStatusLabel(String status) {
  switch (status.toLowerCase()) {
    case 'order_placed':
    case 'placed':
      return 'Order Confirmed';
    // Kept distinct from `order_placed`: both are written in the same instant,
    // so one label for the pair read like the same step twice.
    case 'payment_confirmed':
    case 'paid':
      return 'Payment Confirmed';
    case 'courier_accepted':
      return 'Courier Assigned';
    case 'driver_assigned':
      return 'Driver Assigned';
    case 'packed':
      return 'Order Packed';
    case 'picked_up':
      return 'Picked Up by Courier';
    case 'out_for_delivery':
      return 'Out for Delivery';
    case 'shipped':
      return 'Shipped';
    case 'processing':
      return 'Preparing Your Order';
    case 'delivered':
      return 'Delivered';
    case 'branch_changed':
      return 'Your order will be fulfilled from another store; '
          'delivery timing may change slightly';
    case 'delivery_exception':
    case 'failed_delivery':
      return 'Delivery Attempt Issue';
    case 'payment_failed':
      return 'Payment Failed';
    case 'cancelled':
      return 'Cancelled';
    case 'refunded':
      return 'Refunded';
    default:
      final text = status.replaceAll('_', ' ').trim();
      if (text.isEmpty) return 'Update';
      return text[0].toUpperCase() + text.substring(1);
  }
}

/// Proof-of-delivery wording for `handoverMethod` values.
String handoverLabel(String method) {
  switch (method.toLowerCase()) {
    case 'recipient':
      return 'Handed to the recipient';
    case 'household_member':
      return 'Received by a household member';
    case 'security':
      return 'Received by security';
    case 'contactless':
      return 'Contactless delivery';
    case 'other':
      return 'Received on your behalf';
    default:
      return 'Delivered';
  }
}

/// `courierDriver` on the tracking response — privacy-masked by the server:
/// only the name, a masked phone and a plain vehicle description reach the
/// customer. Never a full number, partner driver id or registration.
class CourierDriver extends Equatable {
  const CourierDriver({
    required this.name,
    this.phoneMasked,
    this.vehicleType,
    this.vehicleMake,
    this.vehicleModel,
    this.vehicleColor,
  });

  final String name;
  final String? phoneMasked;
  final String? vehicleType;
  final String? vehicleMake;
  final String? vehicleModel;
  final String? vehicleColor;

  /// One-line vehicle summary, e.g. "Motorbike" or "Bajaj Boxer Motorbike".
  String get vehicleLabel => [
    vehicleMake,
    vehicleModel,
    vehicleType,
  ].where((part) => part != null && part.trim().isNotEmpty).join(' ');

  @override
  List<Object?> get props => [
    name,
    phoneMasked,
    vehicleType,
    vehicleMake,
    vehicleModel,
    vehicleColor,
  ];
}

/// Live driver GPS point pushed by the courier partner after pickup —
/// `lastDriverLocation` on `GET /shop/orders/{id}/tracking`.
class DriverLocation extends Equatable {
  const DriverLocation({
    required this.latitude,
    required this.longitude,
    this.recordedAt,
  });

  final double latitude;
  final double longitude;
  final DateTime? recordedAt;

  /// A fix older than this is no longer "live" — the courier's device has
  /// stopped reporting, so the card greys out instead of implying movement.
  static const staleAfter = Duration(minutes: 2);

  bool isStale([DateTime? now]) {
    final at = recordedAt;
    if (at == null) return false;
    return (now ?? DateTime.now()).difference(at) > staleAfter;
  }

  /// Coarse "how stale is this fix" label for the tracking card.
  String freshnessLabel([DateTime? now]) {
    final at = recordedAt;
    if (at == null) return '';
    final elapsed = (now ?? DateTime.now()).difference(at);
    if (elapsed <= staleAfter) return 'Live · updated just now';
    final prefix = 'Last updated';
    if (elapsed.inMinutes < 60) return '$prefix ${elapsed.inMinutes}m ago';
    if (elapsed.inHours < 24) return '$prefix ${elapsed.inHours}h ago';
    return '$prefix ${elapsed.inDays}d ago';
  }

  @override
  List<Object?> get props => [latitude, longitude, recordedAt];
}

class ShopOrderTracking extends Equatable {
  const ShopOrderTracking({
    required this.orderId,
    required this.status,
    this.orderNumber,
    this.carrier,
    this.trackingNumber,
    this.estimatedDeliveryDate,
    this.deliveredAt,
    this.shippingAddress,
    this.courierDriver,
    this.lastDriverLocation,
    this.events = const [],
  });

  final String orderId;
  final String status;
  final String? orderNumber;
  final String? carrier;
  final String? trackingNumber;
  final DateTime? estimatedDeliveryDate;
  final DateTime? deliveredAt;
  final ShippingAddress? shippingAddress;

  /// The assigned rider — present from `driver_assigned` onwards.
  final CourierDriver? courierDriver;

  /// Latest courier driver GPS fix; only populated once the order is
  /// `shipped` and the partner is streaming locations.
  final DriverLocation? lastDriverLocation;

  /// Milestones oldest first, so the list reads in the order they happened.
  final List<TrackingTimelineEvent> events;

  bool get isTerminal =>
      status == 'delivered' || status == 'cancelled' || status == 'refunded';

  @override
  List<Object?> get props => [
    orderId,
    status,
    carrier,
    trackingNumber,
    courierDriver,
    lastDriverLocation,
    events,
  ];
}

/// `POST /api/v1/shop/delivery/quote` — live cart + destination pricing before
/// an order exists. The server owns the fee; the app only displays it.
class DeliveryQuote extends Equatable {
  const DeliveryQuote({
    required this.subtotal,
    required this.discount,
    required this.deliveryFee,
    required this.total,
    this.productsTotal,
    this.locationCode,
    this.totalWeightKg,
    this.weightEstimated = false,
    this.estimatedWeightItems = const [],
    this.estimatedDurationMinutes,
    this.estimatedDistanceKm,
  });

  final double subtotal;
  final double discount;
  final double deliveryFee;

  /// `subtotal - discount + deliveryFee` — the amount checkout will charge.
  final double total;
  final double? productsTotal;
  final String? locationCode;
  final double? totalWeightKg;

  /// True when any line fell back to a pack-size/default weight, so the UI
  /// shows an "estimated weight" note instead of blocking the order.
  final bool weightEstimated;
  final List<String> estimatedWeightItems;

  /// Non-sensitive fulfilment estimate from the quote (`fulfillment` block).
  final int? estimatedDurationMinutes;
  final double? estimatedDistanceKm;

  @override
  List<Object?> get props => [
    subtotal,
    discount,
    deliveryFee,
    total,
    weightEstimated,
    estimatedWeightItems,
    estimatedDurationMinutes,
    estimatedDistanceKm,
  ];
}
