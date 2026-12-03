import assert from 'node:assert/strict';
import { readFile } from 'node:fs/promises';
import { once } from 'node:events';
import { test } from 'node:test';
import { PGlite } from '@electric-sql/pglite';
import { createApi } from '../src/http.mjs';

test('loyalty flow validates scope, funds, idempotency, expiry and audit', async (t) => {
  const database = new PGlite();
  await database.exec(await readFile(new URL('../migrations/001_initial.sql', import.meta.url), 'utf8'));
  // PGlite runs one connection. Preserve the transaction boundaries used by the API.
  const pool = { query: database.query.bind(database), async connect() {
    return { query: database.query.bind(database), release() {} };
  } };
  const codes = new Map();
  const server = createApi(pool, { secret: 'unit-test-secret-with-sufficient-length',
    sms: async (phone, code) => codes.set(phone, code) });
  server.listen(0, '127.0.0.1');
  await once(server, 'listening');
  t.after(async () => {
    await new Promise((resolve) => server.close(resolve));
    await database.close();
  });
  async function call(method, path, { data, token, key, status = 200 } = {}) {
    const headers = {};
    if (token) headers.Authorization = 'Bearer ' + token;
    if (key) headers['Idempotency-Key'] = key;
    if (data) headers['Content-Type'] = 'application/json';
    const response = await fetch('http://127.0.0.1:' + server.address().port + path,
      { method, headers, body: data ? JSON.stringify(data) : undefined });
    const output = response.status === 204 ? undefined : await response.json();
    assert.equal(response.status, status, path + ' ' + JSON.stringify(output));
    return output;
  }

  const staffPhone = '+79000000001';
  const customerPhone = '+79000000002';
  const otherPhone = '+79000000003';
  const staffId = (await database.query('INSERT INTO users(phone) VALUES ($1) RETURNING id', [staffPhone])).rows[0].id;
  const ids = [];
  for (const name of ['Двор', 'Полка']) {
    const business = (await database.query(`INSERT INTO businesses(name,mark,category,description,address,contact,hours,published)
      VALUES ($1,'Д',0,'test','test','test','test',true) RETURNING id`, [name])).rows[0].id;
    ids.push(business);
    await database.query('INSERT INTO loyalty_programs(business_id,rate,minimum,expires_days) VALUES ($1,10,20,5)', [business]);
  }
  const [business, otherBusiness] = ids;
  await database.query("INSERT INTO business_employees VALUES ($1,$2,'employee')", [business, staffId]);

  async function signIn(phone, prefix, tryInvalid = false) {
    await call('POST', '/v1/' + prefix + 'auth/code', { data: { phone } });
    const code = codes.get(phone);
    if (tryInvalid) {
      await call('POST', '/v1/auth/code', { data: { phone }, status: 429 });
      await call('POST', '/v1/auth/verify', {
        data: { phone, code: code === '000000' ? '111111' : '000000' }, status: 401 });
    }
    const session = await call('POST', '/v1/' + prefix + 'auth/verify', { data: { phone, code } });
    await call('POST', '/v1/' + prefix + 'auth/verify', { data: { phone, code }, status: 401 });
    return session.token;
  }

  const member = await signIn(customerPhone, '', true);
  const staff = await signIn(staffPhone, 'staff/');
  const other = await signIn(otherPhone, '');
  const memberCall = (method, path, extra) => call(method, '/v1/' + path, { token: member, ...extra });
  assert.equal((await memberCall('GET', 'wallet')).cards.length, 0);
  await memberCall('PUT', 'cards/' + business, { status: 204 });
  await memberCall('PUT', 'cards/' + otherBusiness, { status: 204 });
  await memberCall('PUT', 'cards/' + business, { status: 204 });
  const [card, otherCard] = (await memberCall('GET', 'wallet')).cards;
  await memberCall('PUT', 'cards/order', { data: { ids: [otherCard.id, card.id] }, status: 204 });
  assert.equal((await memberCall('GET', 'wallet')).cards[0].id, otherCard.id);
  await memberCall('PUT', 'favorites/' + business, { data: { value: true }, status: 204 });
  assert.deepEqual((await memberCall('GET', 'wallet')).favorites, [business]);
  await call('GET', '/v1/cards/' + card.id + '/operations', { token: other, status: 404 });
  await call('GET', '/v1/wallet', { token: staff, status: 403 });
  const qr = async (id = card.id) => (await memberCall('POST', 'cards/' + id + '/pass')).token;
  const post = (data, key, status = 200, target = business, token = staff) => call(
    'POST', '/v1/staff/businesses/' + target + '/transactions', { data, key, status, token });
  const earn = { action: 'earn', purchaseKopecks: 100000, pass: await qr() };
  await post(earn, 'purchase_00001', 403, otherBusiness);
  await post(earn, 'purchase_00001', 403, business, member);
  const credited = await post(earn, 'purchase_00001');
  assert.equal(credited.amount, 100);
  assert.deepEqual(await post(earn, 'purchase_00001'), credited);
  await post({ ...earn, purchaseKopecks: 90000 }, 'purchase_00001', 409);
  await post(earn, 'purchase_00002', 409);
  const wrongProgramPass = await qr(otherCard.id);
  await post({ ...earn, pass: wrongProgramPass }, 'purchase_00002', 409);
  const redeemPass = await qr();
  await post({ action: 'redeem', points: 101, pass: redeemPass }, 'redeem_000001', 409);
  await post({ action: 'redeem', points: 30, pass: redeemPass }, 'redeem_000001');
  assert.equal((await memberCall('GET', 'wallet')).cards[1].balance, 70);
  assert.equal((await memberCall('GET', 'cards/' + card.id + '/operations')).length, 2);
  assert.equal((await database.query('SELECT count(*)::integer AS count FROM audit_logs')).rows[0].count, 2);
  await database.query("UPDATE bonus_transactions SET expires_at=now()-interval '1 second' WHERE amount>0");
  assert.equal((await memberCall('GET', 'wallet')).cards[1].balance, 0);
  const logoutPass = await qr();
  await memberCall('DELETE', 'session', { status: 204 });
  await post({ ...earn, pass: logoutPass }, 'purchase_00002', 409);
  await memberCall('GET', 'wallet', { status: 401 });
});
