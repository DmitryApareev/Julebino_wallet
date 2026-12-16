import pg from 'pg';
import { createApi } from './http.mjs';

const { DATABASE_URL, OTP_SECRET, SMS_WEBHOOK_URL, SMS_WEBHOOK_TOKEN, TELEGRAM_WEBHOOK_URL, TELEGRAM_WEBHOOK_TOKEN,
  PORT = '8080', BIND_HOST = '127.0.0.1', TRUST_LOOPBACK_PROXY } = process.env;
if (!DATABASE_URL || !OTP_SECRET || OTP_SECRET.length < 32 || !SMS_WEBHOOK_URL || !SMS_WEBHOOK_TOKEN) {
  throw new Error('Configure DATABASE_URL, OTP_SECRET (32+ characters), SMS_WEBHOOK_URL and SMS_WEBHOOK_TOKEN.');
}
function gateway(endpoint, secret) {
  if (!endpoint && !secret) return undefined;
  if (!endpoint || !secret) throw new Error('Complete webhook configuration.');
  const url = new URL(endpoint);
  if (url.protocol !== 'https:' || url.username || url.password) throw new Error('Webhook must use HTTPS.');
  return async (phone, code) => {
    const response = await fetch(url, {
      method: 'POST', redirect: 'error', signal: AbortSignal.timeout(8000),
      headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + secret },
      body: JSON.stringify({ phone, code, text: 'Код входа в Карту Жулебино: ' + code }),
    });
    await response.body?.cancel();
    if (!response.ok) throw new Error('OTP gateway failed');
  };
}
const pool = new pg.Pool({ connectionString: DATABASE_URL, connectionTimeoutMillis: 5000, statement_timeout: 8000 });
pool.on('error', (error) => console.error('Database connection error', error.code ?? error.name));
const server = createApi(pool, {
  secret: OTP_SECRET,
  trustLoopbackProxy: TRUST_LOOPBACK_PROXY === 'true',
  sms: gateway(SMS_WEBHOOK_URL, SMS_WEBHOOK_TOKEN),
  telegram: gateway(TELEGRAM_WEBHOOK_URL, TELEGRAM_WEBHOOK_TOKEN),
});
server.listen(Number(PORT), BIND_HOST, () => console.log('Julebino API listening on port ' + PORT));
for (const signal of ['SIGINT', 'SIGTERM']) {
  process.once(signal, () => server.close(() => pool.end()));
}
