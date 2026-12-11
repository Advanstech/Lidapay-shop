# LidaPay Shop API — Mobile App Handoff

API contract for the shop & checkout flow in the Flutter app. Interactive Swagger UI
is available at `https://api.advansistechnologies.com/api-doc` (tag: **Shop**); a
self-contained export is also generated at `dist/swagger.html` / `dist/swagger.json`
via `npm run swagger:html`.

**Base URL:** `https://api.advansistechnologies.com`
**Shop base path:** `/api/v1/shop`
**Auth:** `Authorization: Bearer <accessToken>` on all cart/checkout/order endpoints.
Product and category browsing is public.

### Getting a token

Users can sign in with a password via `POST /api/v1/users/login`, or choose
passwordless email-code login via `POST /api/v1/auth/login/request-otp` →
`POST /api/v1/auth/login/verify-otp`. Either flow returns `access_token`,
`refresh_token` and the `user` object. Refresh via
`POST /api/v1/auth/refresh`. Wherever a `userId` is required below, use
`user._id` from the login response (the same value the JWT carries as `sub`).

---

## 1. Pricing contract (important)

Prices are **final, server-computed** — do not add commission or re-apply discounts
in the app.

| Field | Meaning |
|---|---|
| `price` | Base partner price **+ 10% commission** already applied. This is the "original"/list price. |
| `discountPrice` | Promo price (commission also applied). `0` or absent = not discounted. |
| **Effective price** | `discountPrice > 0 ? discountPrice : price` — always display and pay this. |

Images: use `imageUrl` (string) or `images[0]`. The API returns them already
routed through LidaPay (`GET /api/v1/shop/images/{path}`), so load the URL as
returned — do not rewrite or strip the host. Responses are cacheable for a week.

```jsonc
// Product object (abridged)
{
  "_id": "665e1a2b3c4d5e6f7a8b9c0d",
  "name": "Long Mountain Ruby Cabernet 75cl",
  "price": 76.99,          // includes 10% commission
  "discountPrice": 69.29,  // final price if > 0
  "stock": 100,
  "sku": "18339",
  "brand": "Long Mountain",
  "imageUrl": "https://api.advansistechnologies.com/api/v1/shop/images/products/18339.webp",
  "images": ["https://api.advansistechnologies.com/api/v1/shop/images/products/18339.webp"],
  "attributes": { "size": "75cl", "type": "Ruby Cabernet" },
  "category": { "_id": "...", "name": "Alcohol" },
  "active": true,
  "featured": false
}
```

### Product names and metadata contract

Use the API field names exactly as returned. Product display names are always in
`name`; product specifications/metadata are in `attributes`. The API does not
return `productName`, `title`, or a `metadata` alias. Do not derive the display
name from `brand` or another field.

```json
{
  "_id": "665e1a2b3c4d5e6f7a8b9c0d",
  "name": "Samsung Galaxy A05",
  "description": "Budget smartphone with 6.7-inch display",
  "category": { "_id": "665e1a2b3c4d5e6f7a8b9c0e", "name": "Electronics" },
  "images": ["https://cdn.lidapay.com/prod/a05-1.jpg"],
  "imageUrl": "https://cdn.lidapay.com/prod/a05-main.jpg",
  "price": 850,
  "discountPrice": 790,
  "stock": 50,
  "sku": "SAM-A05-128",
  "brand": "Samsung",
  "attributes": { "color": "Black", "storage": "128GB", "ram": "4GB" },
  "weight": 0.3,
  "active": true,
  "featured": false,
  "rating": 4.5,
  "reviewCount": 12,
  "salesCount": 25,
  "createdAt": "2026-09-01T12:00:00.000Z",
  "updatedAt": "2026-09-02T12:00:00.000Z"
}
```

- `attributes` is a key/value object; keys vary by product type and can be
  absent or empty. Model it as an optional string-to-string map, not a fixed
  set of fields.
- Product list and featured-list responses use the envelope
  `{ "products": [...], "total": number, "page": number, "totalPages": number }`.
  Each product's `category` is populated with `_id` and `name`.
- Product detail also populates `category`; it may include `description` and
  `image` in addition to `_id` and `name`.
- `imageUrl` is an optional single URL and `images` is an array of URLs. If
  `imageUrl` is empty or absent, use the first non-empty value in `images`.
- Cart and order line items are snapshots, not full catalog products. They use
  `name` for the line-item name, include `sku` when the product has one, and do
  `description` when the product has one, and do not include `attributes`; fetch
  the product detail endpoint when the UI needs product specifications. Keep
  SKU as a string and show it on order item/detail views to help identify goods
  for delivery. Both SKU and description may be absent on older/incomplete
  catalog products.

---

## 2. Catalog endpoints (public)

| Method | Endpoint | Notes |
|---|---|---|
| GET | `/api/v1/shop/categories?activeOnly=true` | List categories |
| GET | `/api/v1/shop/categories/{id}` | Category detail |
| GET | `/api/v1/shop/products` | Paginated list — params: `page` (default 1), `limit` (default 20, max 100), `category` (category ObjectId), `search` (name/description/brand), `featured=true`, `sortBy`, `sortOrder` (`asc`/`desc`) |
| GET | `/api/v1/shop/products/featured` | Featured products (limit 20) |
| GET | `/api/v1/shop/products/{id}` | Product detail |

```jsonc
// GET /products response
{ "products": [ /* Product[] */ ], "total": 11163, "page": 1, "totalPages": 559 }
```

---

## 3. Cart endpoints (auth required)

> The **server cart is the source of truth at checkout.** The app may keep a local
> cart for snappy UX, but must sync it to the backend before checkout
> (`cart/add` per item, or `cart/update` to reconcile).

Cart line items contain `productId`, `name`, optional `sku`, `price`, `image`
(an array of image URLs), `quantity`, and `discountPrice`. The `GET /cart` response also contains
summary fields at the top level and the raw cart under `cart`; catalog-only
fields such as `attributes` are not copied into cart items.

| Method | Endpoint | Body |
|---|---|---|
| GET | `/api/v1/shop/cart` | — returns `{ items, itemCount, subtotal, discount, total, cart }` with **live prices** |
| POST | `/api/v1/shop/cart/add` | `{ "productId": "<ObjectId>", "quantity": 2 }` |
| PUT | `/api/v1/shop/cart/update` | `{ "productId": "<ObjectId>", "quantity": 3 }` |
| POST | `/api/v1/shop/cart/remove` | `{ "productId": "<ObjectId>" }` |
| DELETE | `/api/v1/shop/cart/clear` | — |

Errors: `400` on insufficient stock / inactive product, `404` when product or cart item missing.

### Delivery quote before checkout

- `GET /api/v1/shop/delivery/rate-card` — public F&N location and weight tariff.
- `POST /api/v1/shop/delivery/quote` — authenticated; body is `{ "shippingAddress": { ... } }`. Returns live `subtotal`, `discount`, `productsTotal`, `deliveryCharge` fields, `deliveryFee`, and the combined `total` without creating an order or changing stock.

Show this quote on the checkout review screen. Requote after changing the cart or destination. All sellable products need a positive catalog `weight` in kg; otherwise quote/checkout returns `400` naming the products that need weight data.

---

## 4. Checkout (auth required)

**`POST /api/v1/shop/checkout`** — creates an order from the server cart.

```jsonc
// Request — shippingAddress is required in practice; other fields are optional
{
  "shippingAddress": {
    "fullName": "Kofi Mensah", "phone": "0241120481",
    "addressLine1": "12 Osu Avenue", "city": "Accra",
    "region": "Greater Accra", "country": "Ghana",
    "email": "kofi@example.com",          // optional
    "addressLine2": "Flat 4B",            // optional
    "postalCode": "GA-001",               // optional
    "deliveryInstructions": "Call first", // optional
    "latitude": 5.555,                    // optional delivery pin; send with longitude
    "longitude": -0.205                   // optional delivery pin; send with latitude
  },
  "deliveryDistanceKm": 8.6,   // optional — driving km from pickup to destination, computed on-device via Google Maps
  "paymentMethod": "momo",   // momo | card | wallet (default "momo")
  "clientReference": "LDP-…" // optional idempotency key, echoed as X-Idempotency-Key
}
// shippingAddress is effectively REQUIRED — user profiles have no address
// fields, so the profile fallback returns 400 "Shipping address incomplete".
```

> **Do not send `redirectUrl` to checkout.** The deployed DTO types the field
> as a number, so the app's `lidapay://…` deep link is rejected with
> `400 [redirectUrl must be a number conforming to the specified constraints]`
> — the exact error that used to stop the flow before the payment sheet. The
> field is optional there; the hosted payment is initiated separately
> (`/payments/initiate`) with the shop callback URL.

### Delivery destination, tariff, and privacy boundary

- `shippingAddress.latitude` / `shippingAddress.longitude` are required together at checkout (latitude `-90` to `90`, longitude `-180` to `180`). Capture the customer's confirmed drop-off pin on-device. A manual pin does not require device-location permission.
- `deliveryDistanceKm` is optional routing metadata only. If omitted, the backend computes pickup-to-customer road distance when both pins and Maps are configured. It never controls the payable delivery fee.
- F&N base rates are Main Accra GHS 25; Spintex/Madina GHS 30; Tema Communities 1–12 GHS 40; Kasoa/Oyarifa GHS 60; Prampram/Dawenya GHS 60; and all outstations a confirmed fixed GHS 80.
- The base includes 3 kg per order. Every started additional kilogram adds GHS 5. The server multiplies each catalog product weight by its cart quantity.
- The app never sends a delivery fee. Checkout stores `deliveryCharge` and returns `deliveryFee` and `total = subtotal - discount + deliveryFee`; pay that exact total.

Only request location permission when the delivery flow requires it. Customer GPS remains private to authenticated checkout/tracking and the assigned courier.

`deliveryUpdates[].location` is a human-readable tracking timeline value; it is
not the customer's or driver's GPS coordinates. Driver GPS is sent separately
by the authenticated courier integration and appears as `lastDriverLocation`
on the customer tracking response.

```jsonc
// Response — the created Order
{
  "_id": "66f...",
  "orderNumber": "LPS260912482913",
  "items": [{ "productId": "...", "name": "...", "sku": "18339", "description": "Product description", "price": 69.29, "quantity": 2, "images": [] }],
  "subtotal": 153.98, "discount": 15.40, "deliveryFee": 25,
  "total": 163.58, "currency": "GHS",
  "deliveryCharge": { "locationCode": "main_accra", "totalWeightKg": 1.2, "baseFeeGhs": 25, "billableAdditionalKg": 0, "additionalWeightFeeGhs": 0, "deliveryFee": 25 },
  "status": "pending", "paymentStatus": "pending",
  "paymentMethod": "momo",
  "deliveryUpdates": [{ "status": "order_placed", "message": "...", "timestamp": "..." }]
}
```

Server-side guarantees: prices re-verified against DB (client prices are ignored),
stock validated & decremented, cart cleared. `400` if cart is empty or stock insufficient.
The order item's `sku` is copied from the server's product catalog, not accepted
from the checkout request. The app should display it for item identification
and preserve it as a string (SKUs can contain letters or leading zeroes).
The optional order-item `description` is likewise copied from the catalog by
the server. Display it where it helps the customer identify the ordered item.

---

## 5. Payment (initiated by the app)

After checkout, initiate payment for `order.total` through either provider:

The app offers two payment options at checkout — **Advansis Pay (ExpressPay)** and
**Mobile Money (GTPay)**. Both carry the same `shopOrderNumber` linkage so the
backend marks the order paid/failed automatically when payment completes.

### Option A — Advansis Pay / ExpressPay (LIVE — primary): `POST /api/v1/advansispay/initiate-payment`

```jsonc
{
  "firstName": "Kofi", "lastName": "Mensah",
  "email": "kofi@example.com",
  "phoneNumber": "233241120481",
  "userId": "<user ObjectId>",
  "amount": 163.58,
  "shopOrderNumber": "LPS260912482913",      // ← links payment to the order
  "orderDesc": "Lidapay shop order LPS260912482913",
  "transType": "MOMO"
}
// → { data: { checkoutUrl, token, "order-id": "ADV-..." } }
// Open checkoutUrl; use the supported LidaPay return flow and verify via API.
```

Confirm via `POST /api/v1/advansispay/query-transaction` with `{ "token": "..." }`.
On final outcome — from the post-URL callback, the redirect callback, or your
`query-transaction` poll — the backend marks the order `paymentStatus:
success`/`failed` and advances `status` to `paid`. This is the same integration
that already serves airtime payments in production; shop linkage activates only
when `shopOrderNumber` (or an `LPS…` token in `payTransRef`/`orderDesc`) is
present.

> **Web / e-commerce clients:** pass `returnUrl` (browser redirect target) and
> optionally `webhookUrl` + `webhookSecret` (signed server-to-server
> notification) at initiation — the mobile `lidapay://` deep link only applies
> when `returnUrl` is absent. See `ADVANSISPAY_WEB_INTEGRATION.md`.

### Option B — Mobile Money / GTPay (GTBank): `POST /api/v1/gtpay/pay`

**Primary GTPay action — debit the customer's mobile-money wallet.**
`debitwallet` is the expected service for a customer paying for an order:
GTBank requests a debit from the customer's mobile-money number in
`ServiceNumber`, then the final response may arrive later from the telco.
GTBank has cleared LidaPay for production. GTPay may be offered as a shop
payment option using the production `debitwallet` service returned by service
discovery, once the backend authorization gap described
in [GTPAY_PRODUCTION_INTEGRATION.md](./GTPAY_PRODUCTION_INTEGRATION.md) is
closed. The app must still confirm completion by checking the status endpoint;
initiation is asynchronous and is not proof of payment.

```jsonc
{
  "userId": "<user ObjectId>",
  "userName": "kowusu",
  "shopOrderNumber": "LPS260912482913",      // ← links payment to the order
  "ServiceDetails": {
    "ServiceName": "debitwallet",            // GTBank customer-payment service for this shop flow
    "ServiceNumber": "0241120481",           // the momo number to debit (customer-selected)
    "SecondaryServiceNumber": "",
    "Amount": "163.58",                      // string, exact order total
    "Remarks": "Lidapay shop order LPS260912482913",
    "PaidBy": "Kofi Mensah",
    "PayeeName": "Lidapay"
  }
}
// → { data: { PartnerTransId, GTBTransId, Status: "PENDING", Data: { Network, TotalAmount } } }
```

`PartnerTransId` is optional and may be generated by the backend; persist the
returned `data.PartnerTransId` and use it with
`POST /api/v1/gtpay/status` and `{ "PartnerTransId": "..." }` to check the
result (`COMPLETED` / `PENDING` / `FAILED`). `PENDING` means GTBank may still
be waiting for the customer's mobile-money operator/telco to return its
response; that response can arrive after the initial pay request. Keep the
order in a pending/verifying state and continue querying `/status` with the
same `PartnerTransId` (use a measured backoff and resume checks when the app
returns to the foreground). Only the final server-reconciled status decides
whether the order is paid or failed. If the request times out or returns
`PAYMENT_STATUS_UNKNOWN`, check status before any retry; do not start a second
payment while the telco response is outstanding. Do NOT use `creditwallet` for this checkout: it is the opposite money direction
(credit/inflow) and is reserved for separately supported wallet credit flows.
`banktrf` is for a bank transfer/payout and is not the customer's normal
mobile-money payment method.

> **Always pass the shop `orderNumber`** — via `shopOrderNumber` on either
> provider (or an `LPS…` token in `payTransRef`/`orderDesc` on ExpressPay) — so
> the payment reconciles to the order.

---

## 6. Orders & tracking (auth required unless noted)

| Method | Endpoint | Notes |
|---|---|---|
| GET | `/api/v1/shop/orders?page=1&limit=20` | Current user's order history → `{ orders: Order[], total, page, totalPages }` |

| GET | `/api/v1/shop/orders/{id}` | Order detail (own orders only) |
| GET | `/api/v1/shop/orders/number/{orderNumber}` | **Public** lookup by order number — returns the full order **without** customer GPS coordinates; treat `orderNumber` as a shareable tracking ID, don't expose it where it shouldn't be |
| GET | `/api/v1/shop/orders/{id}/tracking` | Tracking: `orderNumber`, `status`, `trackingNumber`, `carrier`, `courierDriver` (privacy-masked), `estimatedDeliveryDate`, `deliveredAt`, `deliveryUpdates[]`, `lastDriverLocation`, `shippingAddress` (with `latitude`/`longitude` when shared) |
| POST | `/api/v1/shop/orders/{id}/cancel` | `{ "reason": "..." }` — only pending/processing orders; restores stock |

### Status values

- **`status`**: `pending` → `paid` → `processing` → `shipped` → `delivered` (also `cancelled`, `refunded`)
- **`paymentStatus`**: `pending` | `success` | `failed` | `refunded`
- **`deliveryUpdates[].status`**: `order_placed`, `payment_confirmed`,
  `payment_failed`, `courier_accepted`, courier events (`driver_assigned`,
  `packed`, `picked_up`, `out_for_delivery`, `delivered`, `delivery_exception`,
  `failed_delivery`), `branch_changed` (fulfilment reroute — intentionally
  generic, see below), and raw order-status values (`paid`, `processing`,
  `shipped`, `cancelled`, `refunded`) pushed by fulfilment/admin updates —
  render as a timeline. All of these except the `branch_changed`/admin entries
  have been verified live against the production courier integration
  (December 10, 2026).

### Live driver map & Order Tracking screen updates (Mobile App Responsibilities)

The mobile app is **read-only** for courier tracking: it never calls `/api/v1/courier/*` or includes courier partner credentials. Instead, when the customer opens the **Track Order** screen, the app calls:

```http
GET /api/v1/shop/orders/{order._id}/tracking
Authorization: Bearer <customer-access-token>
```
*(Use the order's Mongo `_id`, not `orderNumber`.)*

Example response (shapes verified against live production courier traffic, December 10, 2026):
```json
{
  "_id": "66f000000000000000000001",
  "orderNumber": "LPS261104123456",
  "status": "shipped",
  "carrier": "Frank Courier",
  "trackingNumber": "FRANK-TRACK-0001",
  "estimatedDeliveryDate": "2026-11-04T12:00:00.000Z",
  "deliveredAt": null,
  "shippingAddress": {
    "fullName": "Kofi Mensah",
    "phone": "0241120481",
    "addressLine1": "12 Osu Avenue",
    "city": "Accra",
    "region": "Greater Accra",
    "country": "Ghana"
  },
  "courierDriver": {
    "name": "King Nabla",
    "phoneMasked": "***-***-3201",
    "vehicle": { "type": "Motorbike" }
  },
  "lastDriverLocation": {
    "latitude": 5.6037,
    "longitude": -0.187,
    "recordedAt": "2026-11-04T10:15:05.000Z"
  },
  "deliveryUpdates": [
    {
      "status": "order_placed",
      "message": "Order has been placed successfully",
      "timestamp": "2026-11-04T09:30:00.000Z"
    },
    {
      "status": "payment_confirmed",
      "message": "Payment confirmed successfully",
      "timestamp": "2026-11-04T09:30:05.000Z"
    },
    {
      "status": "courier_accepted",
      "message": "Courier accepted the delivery job",
      "timestamp": "2026-11-04T09:45:00.000Z"
    },
    {
      "status": "driver_assigned",
      "timestamp": "2026-11-04T09:50:00.000Z"
    },
    {
      "status": "packed",
      "timestamp": "2026-11-04T09:55:00.000Z"
    },
    {
      "status": "picked_up",
      "message": "Parcel picked up",
      "timestamp": "2026-11-04T10:00:00.000Z"
    },
    {
      "status": "out_for_delivery",
      "message": "Driver is on the way to the recipient",
      "location": "Osu, Accra",
      "timestamp": "2026-11-04T10:15:00.000Z"
    }
  ]
}
```

Note how real courier events (`driver_assigned`, `packed`, …) frequently arrive **without** `message` or `location` — both are optional in the courier contract. Render a localized fallback label per status and only append `message`/`location` when present; never show empty rows.

Once the courier completes the job, the final entry is:

```json
{
  "status": "delivered",
  "recipientName": "Ama Mensah",
  "handoverMethod": "recipient",
  "timestamp": "2026-11-04T10:42:00.000Z"
}
```

`handoverMethod` is one of `recipient`, `household_member`, `security`, `contactless`, `other` — render it as the proof-of-delivery line (e.g. "Delivered to Ama Mensah · received by household member"). The partner's internal `proofReference` is never exposed to customers.

#### What the Mobile App Needs to Implement on the Tracking Screen:

1. **Render the Live Driver Pin on Google Maps (`lastDriverLocation`)**
   - Configure the Google Maps SDK for Android/iOS using LidaPay's own restricted Google Maps API key (never embed courier partner credentials in the app).
   - When `status === "shipped"` and `lastDriverLocation` is present (`latitude`, `longitude`), display the map with a driver/rider marker at those coordinates. Positions only exist **after `picked_up`** — there is no driver location while the order is `processing` or before pickup.
   - Show a staleness/timestamp indicator (e.g., *"Updated X seconds ago"*) derived from `lastDriverLocation.recordedAt`. The server discards out-of-order positions, so when the courier's connectivity is poor `recordedAt` can age — grey out the marker and show "last updated X min ago" once it is older than ~2 minutes instead of presenting it as live.

2. **Poll Every 5–10 Seconds While the Tracking Screen is Active — courier progress has no push notifications**
   - While the order `status` is `"processing"` or `"shipped"` **and** the tracking screen is visible in the foreground, poll `GET /api/v1/shop/orders/{order._id}/tracking` every **5–10 seconds**.
   - Update/animate the Google Maps marker whenever `lastDriverLocation` changes.
   - **Stop polling** immediately when the customer leaves the screen, backgrounds the app, or when `status` reaches `"delivered"` or `"cancelled"`.
   - **Important:** the backend does **not** dispatch FCM or in-app push notifications for courier events (`driver_assigned`, `packed`, `picked_up`, `out_for_delivery`, `delivered`) or GPS updates. Do not wait for a push. Refresh the order list/detail when the app returns to the foreground or the user opens the orders tab, so progress that happened while the app was closed is still surfaced.

3. **Display the Delivery Status Timeline (`deliveryUpdates`)**
   - **Sort client-side by `timestamp`** — the courier backend may batch events, so array order is not guaranteed to match event time.
   - Render `deliveryUpdates` as a step-by-step timeline showing `status`, optional `message`, optional `location`, and `timestamp`. `message`/`location` are often absent on real courier events — fall back to these localized labels and append the partner's `message`/`location` only when present:
     - `order_placed` → *"Order Confirmed"*
     - `payment_confirmed` → *"Payment Confirmed"* (two distinct rows — the backend writes both in the same instant, so sharing one label made the timeline look like a repeated step)
     - `courier_accepted` → *"Courier Assigned"*
     - `driver_assigned` → *"Driver Assigned"* (the driver card below appears at this point)
     - `packed` → *"Order Packed"*
     - `picked_up` → *"Picked Up by Courier"*
     - `out_for_delivery` → *"Out for Delivery"*
     - `branch_changed` → *"Your order will be fulfilled from another store; delivery timing may change slightly"*
     - `delivery_exception` / `failed_delivery` → *"Delivery Attempt Issue"* (show warning state)
     - `delivered` → *"Delivered"* (with `recipientName` / `handoverMethod` when present)

4. **Display Carrier & ETA Summary Header**
   - Show `carrier` (e.g., `"Frank Courier"`), `trackingNumber` (e.g., `"FRANK-TRACK-0001"`), and `estimatedDeliveryDate` (or `deliveredAt` once completed) at the top of the tracking card. `carrier`/`trackingNumber` first appear at `courier_accepted`; `estimatedDeliveryDate` can be revised by later courier events — re-render it on every poll instead of caching it.

5. **Display the Driver Card (`courierDriver`)**
   - After `driver_assigned`, the response includes `courierDriver`: `name`, `phoneMasked` (e.g. `"***-***-3201"`), and `vehicle` with optional `type`/`make`/`model`/`color`. Render it as a "Your rider" card (e.g. *"King Nabla · Motorbike"*).
   - Privacy is enforced server-side: the driver's full phone number, `partnerDriverId`, and vehicle registration number are **never** returned to the customer. `phoneMasked` is display-only — do not build a call-the-driver button or expect a dialable number.
   - All `vehicle` fields are optional during the integration phase; the whole `courierDriver` object is absent until the courier sends `driver_assigned`.

#### Mobile App Responsibilities for Delivery Distance

Before checkout, the mobile app should:

- **Capture the customer's delivery destination** on the map (latitude/longitude) — either by placing a pin or reverse-geocoding a typed address.
- **Send `shippingAddress.latitude`/`longitude`** at checkout so the courier partner can see the exact drop-off point.
- Optionally **send `deliveryDistanceKm`** — the driving km computed by the app via Google Maps from the pickup point to the customer destination. When omitted, the backend computes it server-side if coordinates are available.

### Recommended app flow

```
Browse products → sync cart → POST /delivery/quote → POST /checkout (get orderNumber + total)
→ initiate payment (GTPay or ExpressPay, amount = order.total)
→ poll payment status endpoint → poll GET /orders/{id} until status=paid
→ tracking screen reads GET /orders/{id}/tracking
```

---

## 7. Known caveats

- Payment → order reconciliation is automatic on **both** providers when
  `shopOrderNumber` is sent: on `COMPLETED` the order becomes
  `paymentStatus: success` / `status: paid`; on `FAILED`/`DECLINED` it becomes
  `paymentStatus: failed` (order stays `pending`, so payment can be retried).
  GTBank has cleared GTPay for production. The API initiation response may be
  `PENDING`; only the final server-reconciled status is a receipt state.
- The server calculates delivery from the F&N destination/weight tariff. The mobile client must not set the fee or use distance as the price. Positive product weights are mandatory for quote/checkout.
- Admin endpoints (`/admin/orders/*`, product/category writes) exist in Swagger but
  are not for app use.