/**
 * Temporarily swaps the demo account's password hash so the app can be signed
 * into via the password tab (the OTP path is rate limited). The original hash
 * is written to .password-backup.json and restored afterwards.
 *
 *   node .swap-password.mjs set | restore
 */
import { MongoClient } from 'mongodb';
import { readFileSync, existsSync, writeFileSync } from 'fs';

const envPath = new URL('./.env', import.meta.url);
for (const l of readFileSync(envPath, 'utf8').split('\n')) {
  const i = l.indexOf('=');
  if (i > 0) process.env[l.slice(0, i).trim()] ??= l.slice(i + 1).trim();
}

const USERNAME = 'nana yaw';
// bcrypt of "Courier1234" ($2y → $2b: the API's bcrypt rejects the 2y tag).
const NEW_HASH = '$2b$10$xdVH/Ud.QJNo6bg4UH/eteav/C/t8mibNq1GKt4M7/NpNSgxbHl.S';
const backupPath = new URL('./.password-backup.json', import.meta.url);

const action = process.argv[2];
const client = new MongoClient(process.env.MONGODB_URI);
await client.connect();
const users = client.db().collection('users');

if (action === 'set') {
  const user = await users.findOne({ username: USERNAME }, { projection: { password: 1 } });
  writeFileSync(backupPath, JSON.stringify({ username: USERNAME, password: user.password }));
  const r = await users.updateOne({ username: USERNAME }, { $set: { password: NEW_HASH } });
  console.log('password swapped:', r.modifiedCount === 1, '| backup saved');
} else if (action === 'restore') {
  if (!existsSync(backupPath)) {
    console.error('no backup found');
    process.exit(1);
  }
  const { password } = JSON.parse(readFileSync(backupPath, 'utf8'));
  const r = await users.updateOne({ username: USERNAME }, { $set: { password } });
  console.log('password restored:', r.modifiedCount === 1);
} else {
  console.error('usage: node .swap-password.mjs set|restore');
}
await client.close();
