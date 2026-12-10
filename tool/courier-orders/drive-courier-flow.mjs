#!/usr/bin/env node
/**
 * Drive one paid order through the whole Frank lifecycle (accept → rider →
 * packed → picked_up → out_for_delivery → GPS stream → delivered) so the
 * customer app can be watched in real time.
 *
 *   node drive-courier-flow.mjs LPS261209463123
 *   node drive-courier-flow.mjs LPS261209463123 --hold 180
 *
 * `--hold <seconds>` stops at `out_for_delivery` and keeps streaming GPS for
 * that long instead of delivering — the job stays in flight so the rider pin
 * can be watched on a real device (Frank posts a fix every 5–10 s while the
 * rider is en route).
 *
 * Handy after `create-paid-orders.mjs`: the order leaves Frank's `available`
 * queue and the tracking drawer fills in live on an 8 s poll.
 */
import { createHash, createHmac, randomUUID } from 'crypto';
import { MongoClient } from 'mongodb';
import { readFileSync, existsSync } from 'fs';
import { dirname, join } from 'path';
import { fileURLToPath } from 'url';

const here = dirname(fileURLToPath(import.meta.url));
const envPath = join(here, '.env');
if (existsSync(envPath)) {
  for (const line of readFileSync(envPath, 'utf8').split('\n')) {
    const t = line.trim();
    if (!t || t.startsWith('#')) continue;
    const i = t.indexOf('=');
    if (i === -1) continue;
    const k = t.slice(0, i).trim();
    if (!(k in process.env)) process.env[k] = t.slice(i + 1).trim();
  }
}

const API = (process.env.API_BASE || 'https://api.advansistechnologies.com').replace(/\/$/, '');
const partnerId = process.env.COURIER_PARTNER_ID;
const secret = process.env.COURIER_PARTNER_SECRET;
const orderNumber = process.argv[2];
const trackingNumber = `FRANK-SIM-${randomUUID().slice(0, 6).toUpperCase()}`;
const holdFlag = process.argv.indexOf('--hold');
const holdSeconds =
  holdFlag > 0 ? Math.max(0, parseInt(process.argv[holdFlag + 1] || '0', 10) || 0) : 0;
const driver = {
  name: process.env.DRIVER_NAME || 'Yaw Mensah',
  phone: process.env.DRIVER_PHONE || '0244000111',
  vehicle: { type: 'Motorbike', make: 'Haojue', model: 'HJ125', color: 'Blue' },
};

if (!orderNumber) {
  console.error('usage: node drive-courier-flow.mjs <orderNumber>');
  process.exit(1);
}

const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

async function call(method, path, body) {
  const raw = body ? JSON.stringify(body) : '';
  const timestamp = Math.floor(Date.now() / 1000).toString();
  const eventId = `sim-${timestamp}-${randomUUID().slice(0, 8)}`;
  const canonical = [
    timestamp,
    eventId,
    method,
    path,
    createHash('sha256').update(raw).digest('hex'),
  ].join('\n');
  const signature = createHmac('sha256', Buffer.from(secret, 'hex'))
    .update(canonical)
    .digest('hex');
  const res = await fetch(`${API}${path}`, {
    method,
    headers: {
      'Content-Type': 'application/json',
      'X-Partner-Id': partnerId,
      'X-Timestamp': timestamp,
      'X-Event-Id': eventId,
      'X-Signature': signature,
    },
    body: raw || undefined,
  });
  const json = await res.json().catch(() => null);
  return { status: res.status, json };
}

const now = () => new Date().toISOString();

async function event(status, extra = {}) {
  const r = await call('POST', `/api/v1/courier/jobs/${orderNumber}/events`, {
    status,
    occurredAt: now(),
    trackingNumber,
    ...extra,
  });
  console.log(
    `${status.padEnd(18)} → HTTP ${r.status} ${JSON.stringify(r.json ?? {}).slice(0, 140)}`,
  );
  return r;
}

async function location(lat, lng) {
  const r = await call('POST', `/api/v1/courier/jobs/${orderNumber}/location`, {
    latitude: Number(lat.toFixed(6)),
    longitude: Number(lng.toFixed(6)),
    recordedAt: now(),
  });
  console.log(
    `gps ${lat.toFixed(5)},${lng.toFixed(5)}   → HTTP ${r.status} ${JSON.stringify(r.json ?? {}).slice(0, 100)}`,
  );
}

// Pickup (branch) and destination (customer pin) come from the live order so
// the pin walks the real route rather than a fixed line.
const client = new MongoClient(process.env.MONGODB_URI);
await client.connect();
const order = await client.db().collection('orders').findOne({ orderNumber });
await client.close();
if (!order) {
  console.error(`order ${orderNumber} not found`);
  process.exit(1);
}
const from = order.pickupAddress ?? { latitude: 5.6413169, longitude: -0.164472 };
const to = order.shippingAddress ?? {};
console.log(
  `driving ${orderNumber}  ${order.status}/${order.paymentStatus}  ` +
    `pickup ${from.latitude},${from.longitude} → drop ${to.latitude},${to.longitude}` +
    `\ntrackingNumber ${trackingNumber}\n`,
);

const accept = await call('POST', `/api/v1/courier/jobs/${orderNumber}/accept`, {
  bookingReference: `FRANK-SIM-${Date.now()}`,
  trackingNumber,
});
console.log(`accept             → HTTP ${accept.status} ${JSON.stringify(accept.json ?? {}).slice(0, 140)}`);
// A 409 just means someone already accepted it; the rest of the drive still works.
if (accept.status >= 400 && !/already/i.test(JSON.stringify(accept.json ?? {}))) {
  process.exit(1);
}

await sleep(6000);
// The rider card is populated from this event's `driver` object only — the
// accept body is ignored for it.
await event('driver_assigned', { driver });
await sleep(6000);
await event('packed', {
  message: 'Parcel packed at the Melcom East Legon branch',
  location: 'East Legon Branch, Accra',
});
await sleep(6000);
await event('picked_up', { location: 'Mensah Wood Ave, Accra' });
await sleep(6000);
await event('out_for_delivery', {
  message: 'Driver is on the way to the recipient',
  location: 'Ringway Estates, Osu',
  estimatedDeliveryDate: new Date(Date.now() + 40 * 60 * 1000).toISOString(),
});

// Walk the pin from the branch to the customer so the app's poll shows it
// moving, then close the job — unless `--hold` asked us to leave it en route.
if (holdSeconds > 0) {
  const pings = Math.max(1, Math.floor(holdSeconds / 8));
  for (let i = 1; i <= pings; i++) {
    await sleep(8000);
    // Stops short of 1 so the rider is still on the way, never "arrived".
    const f = (i / (pings + 2)) * 0.9;
    await location(
      from.latitude + (to.latitude - from.latitude) * f,
      from.longitude + (to.longitude - from.longitude) * f,
    );
  }
  console.log(`\nheld: ${orderNumber} is still out for delivery with live GPS`);
  process.exit(0);
}

const steps = 5;
for (let i = 1; i <= steps; i++) {
  await sleep(8000);
  const f = i / steps;
  await location(
    from.latitude + (to.latitude - from.latitude) * f,
    from.longitude + (to.longitude - from.longitude) * f,
  );
}

await sleep(6000);
await event('delivered', {
  location: `${to.addressLine1 ?? 'destination'}, ${to.city ?? 'Accra'}`,
  recipientName: to.fullName,
  handoverMethod: 'household_member',
});
console.log('\nflow complete');
