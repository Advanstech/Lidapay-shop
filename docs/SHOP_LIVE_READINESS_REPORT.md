# Lidapay Shop — Live Readiness Summary Report

**Prepared for:** Stakeholders, Melcom catalogue/ops team, Frank Courier team
**Status date:** 14 December 2026

**Bottom line:** The mobile app's shop module is feature-complete and ready to enter live preparation. Catalogue browsing, cart, pre-checkout delivery quote, payment, order tracking with live rider map, receipts and order history are all implemented. The production courier loop (Frank) was verified end-to-end live on 10 December 2026. What remains is not app build-out but **content and configuration from partners** (Melcom catalogue data, Frank production credentials/handover) and **a short list of backend and release items** before public rollout.

---

## 1. What the mobile app already delivers (ready)

| Area | Status |
|---|---|
| Catalogue: categories, search, pagination, featured/flash deals, product detail sheet with images, attributes, stock, discount strike-through | Done |
| Pricing: app treats server `price` / `discountPrice` as final; never adds commission or recalculates discounts | Done |
| Cart: server-synced; offline-first catalogue cache + queued cart edits with sync notice (in working tree, see §5) | Done |
| Checkout: address sheet with **required** drop-off map pin, `POST /delivery/quote` review sheet (items, discount, delivery fee, total, ETA/distance, "estimated weight" note), place order | Done |
| Payment: Advansis Pay / ExpressPay (live) and MoMo / GTPay initiation linked by `shopOrderNumber`, backend-confirmed only | Done (see GTPay note §5) |
| Orders: history/detail, cancel, shareable itemised receipt, email receipt (`send-receipt`) | Done |
| Tracking: 8-second polling while screen is visible and foregrounded, auto-pause on background, resume refresh of orders, live driver pin with freshness badge and stale-grey after 2 min, chronological timeline with per-status fallback labels, carrier/tracking/ETA header, "Your rider" card (masked phone only), proof-of-delivery line, warning styling for exceptions | Done |
| "Loved" items: persistent heart on cards and detail sheet, per user, on-device | Done (device-local, see §5) |
| Quality gates (verified 14 Dec 2026) | `flutter analyze`: clean · `flutter test`: 329/329 passing, 0 failures |

---

## 2. What the Melcom team must deliver

### 2.1 Mandatory for any new (discounted) product to go live

| Data | Requirement | Why it matters |
|---|---|---|
| `active` | `true` | Inactive products are hidden and rejected at cart add/checkout |
| `stock` + branch assignment | Positive stock on at least one **open, accepting-orders** fulfilment branch covering the whole cart | Checkout validates and decrements stock (`400` on insufficient stock); backend picks the nearest eligible branch (up to 3 stops) |
| **Weight** (kg, positive) | Every sellable product | Delivery quote/checkout is weight-based: base fee includes 3 kg, each started extra kg +GHS 5. Missing weights can block quote/checkout (`400` naming the product) or trigger an "estimated weight" fallback |
| `price` | Set; API returns it with the 10% LidaPay commission already applied | This is the "list" price shown struck-through when discounted. Do not add commission in the data feed |
| `discountPrice` | `> 0` for every promotional product | This is the final price the customer sees and pays. `0`/absent = not discounted. Branch-specific discounts are also supported |
| `name` | Customer-facing display name (include pack size where relevant, e.g. "750g", "1ltr", "52g") | Display name comes only from `name`; pack-size text also feeds the weight fallback |
| `sku` | String, keep leading zeroes | Shown on order items and passed to the courier job to identify goods for delivery |
| `description` | Contains model, size, colour, pack quantity | Copied into order-item snapshots; the customer and rider use it to identify the parcel |
| Images (`imageUrl` / `images[]`) | At least one valid image already routed through LidaPay's image endpoint | Product card/detail display; do not send external hosts expecting rewrite |
| `category` | Assigned to an active category | Category filtering/browsing |
| Branch operations | Keep each branch's **open / accepting-orders status** and stock ledger in sync, and report pickup-time stock discrepancies promptly | Prevents failed checkouts; discrepancies trigger a reroute and a generic "fulfilled from another store" message to the customer |

### 2.2 Promotional / campaign specifics
- Send the **promotional price as `discountPrice`** per product (not a text banner); discounts apply before catalogue discounts server-side.
- Where a campaign reference exists, include `promotionReference` so promo performance can be reconciled.
- Featured / flash-deal placement is driven by `featured = true` and the LidaPay admin selection.
- Remember the rule: **the quote and checkout responses are authoritative** for what the customer actually pays — if Melcom's branch discounts are not synced correctly, the customer will see a different price than intended.

### 2.3 Optional / quality improvements
- Explicit `weight` for **all** products, including non-promo ones, to eliminate "estimated weight" notes.
- Rich `attributes` map per product (size, colour, storage, RAM, type, etc.) — variable keys welcome.
- Multiple high-resolution images per product; complete descriptions.
- `brand`, ratings/review counts/sales counts where available.
- Featured flags for hero/flash-deal carousels and promo campaign references.
- Faster branch stock sync to reduce cancelled items and branch-change reroutes.

### 2.4 What the Melcom team should know
- Customers **never see** the Melcom, shop or branch name: the catalogue is presented as LidaPay products only. Do not rely on in-app merchant branding.
- The app does not collect payment for Melcom, set delivery fees, or send branch IDs/distances — all fulfilment planning, routing and fees are computed server-side by LidaPay.
- Delivery tariff (for reference, charged to the customer): Main Accra GHS 25; Spintex/Madina GHS 30; Tema Communities 1–12 GHS 40; Kasoa/Oyarifa GHS 60; Prampram/Dawenya GHS 60; outstations GHS 80; each started kg above 3 kg adds GHS 5.

---

## 3. What Frank's team should know and do

### 3.1 Already confirmed live (10 Dec 2026)
Real production traffic from Frank's system is flowing through LidaPay: `driver_assigned → packed → picked_up → GPS → out_for_delivery → delivered` events arrive, the customer tracking endpoint returns them, and the app renders them (rider card, proof-of-delivery, stale-GPS handling, fallback labels for events without `message`, client-side timestamp sorting).

### 3.2 Contract Frank's system must keep honouring
- **Sign every request** to `/api/v1/courier/*` with all four headers (`X-Partner-Id`, `X-Timestamp`, `X-Event-Id`, `X-Signature: HMAC-SHA256` over the 5-line canonical string with the hex-decoded 32-byte secret; timestamp in 10-digit Unix seconds, within 5 minutes of server time; GET body hash is the empty-string SHA-256). No `Authorization: Bearer` on courier routes.
- **Poll** `GET /jobs?state=available` (and `state=assigned` for active jobs) about every 30 seconds.
- **Accept** with `bookingReference` required (`trackingNumber` and `estimatedDeliveryDate` optional) using the `orderNumber` (`LPS…`), never the Mongo `_id`.
- **Rider assignment** must be a `driver_assigned` event carrying the `driver` object (`name`, real `phone`, `vehicle.type`; make/model/colour optional). A `driver` sent in the accept body is ignored; keep the rider on every `driver_assigned` (last wins).
- **Event order:** send `picked_up` **before** `out_for_delivery`, `delivered` and all GPS; `picked_up` is what moves the order to `shipped`. Allowed statuses for `/events`: `driver_assigned`, `packed`, `picked_up`, `out_for_delivery`, `delivered`, `delivery_exception`, `failed_delivery`. Do not post `order_placed`, `payment_confirmed`, `courier_accepted` — LidaPay writes those.
- **GPS** via `/location` every 5–10 s **only while the order is `shipped`** and before delivery; out-of-order fixes return `201 stale: true` and are ignored. `recordedAt` must not be more than 60 s in the future.
- **`delivered` is terminal** — the order closes to all further events and GPS. Include `recipientName` and `handoverMethod` (`recipient`, `household_member`, `security`, `contactless`, `other`) with the delivered event; the customer app shows them as the proof-of-delivery line, while `proofReference` is never exposed and photos/personal data must stay out of `message`.
- **Retries:** replay the same body with the same `X-Event-Id`, fresh timestamp and signature; duplicates are deduplicated.
- **Common errors:** `404` = order not accepted yet / unknown; `409` = state violation (e.g. `out_for_delivery`/GPS before `picked_up`, or already delivered/cancelled); `400` = bad ISO timestamp; `503` = server credentials missing on the LidaPay environment.
- **Do not call** customer/admin routes: `/shop/checkout`, `/shop/orders/{id}/tracking`, `/shop/orders/number/…`, `PUT /shop/admin/orders/{id}/delivery`.

### 3.3 What Frank's team must know about how the customer app consumes their data
- **No push notifications for courier events today.** The customer sees progress by polling while the Track Order screen is open (about every 8 s) and when the orders tab refreshes on foreground/return. If Frank's events are delayed or batched, the customer simply sees them on the next poll — the app sorts `deliveryUpdates` by timestamp, so out-of-order arrivals still display chronologically. Timely event posting is therefore the customer's experience.
- **Pricing:** ignore the older line in the handoff implying fees follow `deliveryDistance.km`. The fee is **F&N destination zone + total weight**, computed by LidaPay; distance is routing metadata only and may be absent. Read `deliveryFee` and `deliveryDistance.km` for information; never submit a quote or collect delivery money.
- **ETA can change:** `estimatedDeliveryDate` may be set/revised by later events; the app re-renders it on every poll. `carrier`/`trackingNumber` appear at `courier_accepted`.
- **Job payloads:** include the item `sku` and `description` to help riders identify goods; pickup-only fields (`pickupStops`, `pickupAddress`, branch details) exist only on courier/admin APIs, never on customer payloads.
- **Branch reroutes:** if LidaPay reroutes fulfilment after a stock discrepancy, the customer sees a generic "fulfilled from another store" entry; pickup details for Frank's job must be read from the job payload, not assumed static.

### 3.4 Go-live actions for Frank (from the partner handoff)
1. Replace temporary test credentials with permanent production `COURIER_PARTNER_ID`, 64-hex `COURIER_PARTNER_SECRET` (configured on the matching LidaPay API environment, shared out-of-band only), `COURIER_CARRIER_NAME = Frank Courier`. Secrets stay in Frank's server-side secret manager — never in the app, logs or source control.
2. Re-verify end-to-end with the permanent credentials: signed polling (available + assigned), accept, `driver_assigned` rider card, `picked_up → out_for_delivery → GPS → delivered`, idempotent retry.
3. Driver app must capture and transmit GPS every 5–10 s **only during active (`shipped`) deliveries**.
4. Agree in writing: service coverage, pickup procedures at Melcom branches, SLA, exception handling (`delivery_exception` / `failed_delivery`), proof-of-delivery procedure, and support contacts for both sides.
5. Confirm server clocks are NTP-synchronised (signatures expire at 5 minutes).

---

## 4. Note on delivery pricing wording in the Frank handoff
The Frank handoff's Step 1 note still says the fee is "based on `deliveryDistance.km`". This is superseded: LidaPay charges by destination zone + product weight, and `deliveryDistance` is optional routing metadata that may be missing. Worth correcting in Frank's copy so their ops do not mis-explain fees to riders.

---

## 5. Items owned by LidaPay (app/backend) before public launch
These do not require Melcom or Frank action, but should be tracked:

1. **Uncommitted work:** the offline-first shop layer (local SQLite via drift/sqlite3mc, cached catalogue, queued cart edits + sync notice) sits in the working tree on `main` — 21 files modified, not yet committed or released. It passes analyze/tests but must be committed and shipped in a release build.
2. **Google Maps key:** the current key is marked temporary and must be rotated, restricted (iOS bundle id; Android package + release SHA-1) and passed to release builds via `--dart-define=GOOGLE_MAPS_API_KEY=…` plus native config — otherwise the tracking screen degrades to a coordinates-only view.
3. **Tracking destination pin:** customer order/tracking payloads currently strip `shippingAddress.latitude/longitude` (verified against production). The app draws the driver pin only; a destination marker needs the backend to serialise those fields.
4. **GTPay (MoMo) in shop:** GTBank has cleared production, but the backend authorization gap documented in the integration notes must be closed before offering the MoMo option in shop checkout; ExpressPay/Advansis Pay is the live primary path.
5. **Email receipt:** the app calls `POST /api/v1/shop/orders/{id}/send-receipt`; confirm this is live and monitored in production.
6. **Push notifications:** the backend notification plan lists `order_status` events for shop orders, but no FCM/push is dispatched for courier progress today. Adding it later is the single biggest UX upgrade for delivery tracking.
7. **Loved items** are per-device/per-account only (no favourites endpoint exists); server-synced wishlist is a future enhancement.
8. **Release build health:** the build Mac currently has ~153 MB free disk (100% full), which is blocking local iOS device/release builds (`No space left on device` writing the Dart kernel). Disk needs clearing before a release build can be produced here.
9. **Release gate:** bump app version, set Play `minimumBuild`/`latestBuild` policy so the shop-capable build is enforced, then produce the signed Android app bundle.

---

## 6. Recommended next steps in order
1. **Melcom:** deliver the new discounted product feed with the §2.1 mandatory fields (especially positive weights, `discountPrice`, SKU, description, images, branch stock/status) for a pilot range; validate via a real customer order.
2. **Frank:** swap to permanent credentials, run the §3.4 re-verification, sign off on coverage/SLA/PoD.
3. **LidaPay:** clear the §5 backend items (esp. destination coordinates and GTPay gap), secure the Maps key, commit and build the release, and run one supervised live order end-to-end with Melcom + Frank.
