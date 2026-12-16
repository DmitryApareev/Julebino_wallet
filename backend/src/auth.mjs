import { createHash, createHmac, randomBytes, randomInt, timingSafeEqual } from 'node:crypto';
import { one, requireCondition, transaction } from './db.mjs';

export const digest = (value) => createHash('sha256').update(value).digest('hex');
export const token = () => randomBytes(32).toString('base64url');
export const opaque = (value) => typeof value === 'string' && /^[\w-]{43}$/.test(value);
const checkPhone = (phone) => requireCondition(typeof phone === 'string' && /^\+7\d{10}$/.test(phone),
  400, 'Укажите российский номер в формате +7XXXXXXXXXX.');

export function auth(pool, { secret, sms, telegram }) {
  function otpDigest(phone, code, scope) {
    return createHmac('sha256', secret).update(JSON.stringify([phone, code, scope])).digest('hex');
  }

  return {
    async requestCode(phone, scope, channel = 'sms') {
      requireCondition(['sms', 'telegram'].includes(channel), 400, 'Выберите способ получения кода.');
      const deliver = channel === 'telegram' ? telegram : sms;
      requireCondition(deliver, 503, 'Этот способ получения кода пока недоступен.');
      checkPhone(phone);
      if (scope === 'staff') {
        const employee = await one(pool, `
          SELECT 1 FROM users u LEFT JOIN business_employees e ON e.user_id=u.id
          WHERE u.phone=$1 AND (e.user_id IS NOT NULL OR u.role='admin')`, [phone]);
        requireCondition(employee, 403, 'Вход сотрудника недоступен.');
      }
      const code = String(randomInt(0, 1_000_000)).padStart(6, '0');
      const hash = otpDigest(phone, code, scope);
      const reserved = await one(pool, `
        INSERT INTO otp (phone,digest,expires_at) VALUES ($1,$2, now()+interval '5 minutes')
        ON CONFLICT (phone) DO UPDATE SET digest=excluded.digest, created_at=now(),
          window_started=CASE WHEN otp.window_started <= now()-interval '1 hour' THEN now() ELSE otp.window_started END,
          sends=CASE WHEN otp.window_started <= now()-interval '1 hour' THEN 1 ELSE otp.sends+1 END,
          expires_at=excluded.expires_at, attempts=0, consumed=false
        WHERE otp.created_at <= now()-interval '1 minute'
          AND (otp.sends < 5 OR otp.window_started <= now()-interval '1 hour')
        RETURNING phone`, [phone, hash]);
      requireCondition(reserved, 429, 'Слишком много запросов. Попробуйте позже.');
      try {
        await deliver(phone, code);
      } catch {
        await pool.query('UPDATE otp SET consumed=true WHERE phone=$1 AND digest=$2', [phone, hash]);
        requireCondition(false, 503, 'Не удалось отправить код. Попробуйте через минуту.');
      }
      return { retryAfter: 60 };
    },

    async verify(phone, code, scope) {
      checkPhone(phone);
      requireCondition(typeof code === 'string' && /^\d{6}$/.test(code), 400, 'Введите шестизначный код.');
      const result = await transaction(pool, async (db) => {
        const record = await one(db, `
          UPDATE otp SET attempts=attempts+1
          WHERE phone=$1 AND expires_at>clock_timestamp() AND NOT consumed AND attempts<5
          RETURNING digest`, [phone]);
        if (!record || !timingSafeEqual(Buffer.from(record.digest), Buffer.from(otpDigest(phone, code, scope)))) {
          return null;
        }
        await db.query('UPDATE otp SET consumed=true WHERE phone=$1', [phone]);
        const user = scope === 'member'
          ? await one(db, `INSERT INTO users(phone) VALUES ($1)
              ON CONFLICT(phone) DO UPDATE SET phone=excluded.phone RETURNING id`, [phone])
          : await one(db, `SELECT u.id FROM users u LEFT JOIN business_employees e ON e.user_id=u.id
              WHERE u.phone=$1 AND (e.user_id IS NOT NULL OR u.role='admin') LIMIT 1`, [phone]);
        if (!user) return null;
        const value = token();
        await db.query(`INSERT INTO sessions VALUES ($1,$2,now()+ make_interval(hours => $3),$4)`,
          [digest(value), user.id, scope === 'staff' ? 12 : 720, scope]);
        return { token: value };
      });
      requireCondition(result, 401, 'Код неверен или истёк. Запросите новый код.');
      return result;
    },

    async authenticate(authorization) {
      const value = authorization?.startsWith('Bearer ') ? authorization.slice(7) : '';
      requireCondition(opaque(value), 401, 'Войдите в аккаунт.');
      const hash = digest(value);
      const session = await one(pool, `
        SELECT s.user_id, s.scope, u.role FROM sessions s JOIN users u ON u.id=s.user_id
        WHERE s.digest=$1 AND s.expires_at>now()`, [hash]);
      requireCondition(session, 401, 'Сеанс завершён. Войдите заново.');
      return { ...session, hash };
    },
  };
}
