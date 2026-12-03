import pg from 'pg';
import { createApi } from './http.mjs';

const { DATABASE_URL, OTP_SECRET, SMS_WEBHOOK_URL, SMS_WEBHOOK_TOKEN,
  PORT = '8080', BIND_HOST = '127.0.0.1', TRUST_LOOPBACK_PROXY } = process.env;
if (!DATABASE_URL || !OTP_SECRET || OTP_SECRET.length < 32 || !SMS_WEBHOOK_URL || !SMS_WEBHOOK_TOKEN) {
  throw new Error('Configure DATABASE_URL, OTP_SECRET (32+ characters), SMS_WEBHOOK_URL and SMS_WEBHOOK_TOKEN.');
}
const smsUrl = new URL(SMS_WEBHOOK_URL);
if (smsUrl.protocol !== 'https:' || smsUrl.username || smsUrl.password) {
  throw new Error('SMS_WEBHOOK_URL must be HTTPS.');
}
const pool = new pg.Pool({ connectionString: DATABASE_URL, connectionTimeoutMillis: 5000, statement_timeout: 8000 });
pool.on('error', (error) => console.error('Database connection error', error.code ?? error.name));
const server = createApi(pool, {
  secret: OTP_SECRET,
  trustLoopbackProxy: TRUST_LOOPBACK_PROXY === 'true',
  async sms(phone, code) {
    const response = await fetch(smsUrl, {
      method: 'POST', redirect: 'error', signal: AbortSignal.timeout(8000),
      headers: { 'Content-Type': 'application/json', Authorization: 'Bearer ' + SMS_WEBHOOK_TOKEN },
      body: JSON.stringify({ phone, code, text: 'Код входа в Карту Жулебино: ' + code }),
    });
    await response.body?.cancel();
    if (!response.ok) throw new Error('SMS gateway failed');
  },
});
server.listen(Number(PORT), BIND_HOST, () => console.log('Julebino API listening on port ' + PORT));
for (const signal of ['SIGINT', 'SIGTERM']) {
  process.once(signal, () => server.close(() => pool.end()));
}
