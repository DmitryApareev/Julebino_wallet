import { businessColumns } from './business.mjs';
import { digest, token } from './auth.mjs';
import { one, requireCondition, rows, transaction } from './db.mjs';

export const uuid = (value) => typeof value === 'string' &&
  /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i.test(value);

export function wallet(pool) {
  async function lockUser(db, user) {
    await db.query('SELECT id FROM users WHERE id=$1 FOR UPDATE', [user]);
  }

  return {
    snapshot: (user) => transaction(pool, async (db) => {
      await db.query('SET TRANSACTION ISOLATION LEVEL REPEATABLE READ READ ONLY');
      const profile = await one(db, 'SELECT name,phone,photo,notifications FROM users WHERE id=$1', [user]);
      const businesses = await rows(db, `
        SELECT ${businessColumns}
        FROM businesses b JOIN loyalty_programs p ON p.business_id=b.id
        WHERE b.published OR EXISTS (SELECT 1 FROM loyalty_cards c WHERE c.program_id=p.id AND c.user_id=$1)
        ORDER BY b.name`, [user]);
      const cards = await rows(db, `
        SELECT c.id,p.business_id AS "businessId",COALESCE(sum(t.remaining),0)::double precision AS balance,
          min(t.expires_at) AS "nextExpiry"
        FROM loyalty_cards c JOIN loyalty_programs p ON p.id=c.program_id
        LEFT JOIN bonus_transactions t ON t.card_id=c.id AND t.remaining>0
          AND (t.expires_at IS NULL OR t.expires_at>now())
        WHERE c.user_id=$1 GROUP BY c.id,p.business_id ORDER BY c.position,c.id`, [user]);
      const favorites = (await rows(db, 'SELECT business_id FROM favorites WHERE user_id=$1', [user]))
        .map((item) => item.business_id);
      return { profile, businesses, cards, favorites };
    }),

    add: (user, business) => transaction(pool, async (db) => {
      await lockUser(db, user);
      const program = await one(db, `SELECT p.id FROM loyalty_programs p JOIN businesses b ON b.id=p.business_id
        WHERE b.published AND b.id=$1`, [business]);
      requireCondition(program, 404, 'Программа лояльности недоступна.');
      await db.query(`INSERT INTO loyalty_cards(user_id,program_id,position)
        SELECT $1,$2,coalesce(max(position)+1,0) FROM loyalty_cards WHERE user_id=$1
        ON CONFLICT (user_id,program_id) DO NOTHING`, [user, program.id]);
    }),

    reorder: (user, ids) => transaction(pool, async (db) => {
      requireCondition(Array.isArray(ids) && ids.length <= 10000 && ids.every(uuid), 400, 'Проверьте список карт.');
      const unique = new Set(ids.map((id) => id.toLowerCase()));
      await lockUser(db, user);
      const cards = await rows(db, 'SELECT id FROM loyalty_cards WHERE user_id=$1', [user]);
      requireCondition(cards.length === ids.length && unique.size === ids.length &&
        cards.every((card) => unique.has(card.id)), 409, 'Список карт изменился. Обновите экран.');
      await db.query(`UPDATE loyalty_cards c SET position=ordered.position-1
        FROM unnest($2::uuid[]) WITH ORDINALITY AS ordered(id,position)
        WHERE c.id=ordered.id AND c.user_id=$1`, [user, ids]);
    }),

    async favorite(user, business, value) {
      requireCondition(typeof value === 'boolean', 400, 'Укажите значение избранного.');
      if (!value) {
        await pool.query('DELETE FROM favorites WHERE user_id=$1 AND business_id=$2', [user, business]);
        return;
      }
      const found = await one(pool, 'SELECT id FROM businesses WHERE id=$1 AND published', [business]);
      requireCondition(found, 404, 'Организация недоступна.');
      await pool.query('INSERT INTO favorites VALUES ($1,$2) ON CONFLICT DO NOTHING', [user, business]);
    },

    removeAccount: (user,session) => transaction(pool, async db => {
      const account = await one(db, 'SELECT phone,role FROM users WHERE id=$1 FOR UPDATE', [user]);
      const fresh = await one(db, `SELECT 1 FROM sessions WHERE user_id=$1 AND digest=$2 AND scope='member'
        AND expires_at>clock_timestamp()+interval '720 hours'-interval '10 minutes' FOR UPDATE`, [user,session]);
      requireCondition(fresh, 409, 'Для удаления выйдите и войдите заново. Подтвердите удаление в течение 10 минут.');
      const owner = await one(db, "SELECT 1 FROM business_employees WHERE user_id=$1 AND role='owner'", [user]);
      requireCondition(account.role==='customer' && !owner,409,'Сначала передайте права владельца или администратора через поддержку.');
      await db.query('DELETE FROM otp WHERE phone=$1',[account.phone]);
      await db.query('DELETE FROM sessions WHERE user_id=$1',[user]);
      await db.query('DELETE FROM business_employees WHERE user_id=$1',[user]);
      await db.query('DELETE FROM notifications WHERE user_id=$1',[user]);
      await db.query('DELETE FROM bookings WHERE user_id=$1',[user]);
      await db.query('DELETE FROM favorites WHERE user_id=$1',[user]);
      await db.query(`UPDATE users SET phone='deleted:'||id::text,name='',photo='',notifications=false WHERE id=$1`,[user]);
    }),

    async profile(user, { name, photo, notifications }) {
      requireCondition(typeof name === 'string' && name.length <= 100 && typeof photo === 'string'
        && photo.length <= 500 && typeof notifications === 'boolean', 400, 'Проверьте данные профиля.');
      if (photo !== '') {
        let url;
        try { url = new URL(photo); } catch { /* Validation below. */ }
        requireCondition(url?.protocol === 'https:' && !url.username && !url.password,
          400, 'Укажите HTTPS-ссылку на фото.');
      }
      await pool.query("UPDATE users SET name=$2,photo=$3,notifications=$4 WHERE id=$1 AND phone LIKE '+7%'",
        [user, name.trim(), photo, notifications]);
    },

    async operations(user, card) {
      if (card) {
        const owned = await one(pool, 'SELECT 1 FROM loyalty_cards WHERE id=$1 AND user_id=$2', [card, user]);
        requireCondition(owned, 404, 'Карта не найдена.');
      }
      return rows(pool, `SELECT t.amount,t.created_at AS date,
        (CASE WHEN t.amount>0 THEN 'Начисление · ' ELSE 'Списание · ' END)||b.name AS label
        FROM bonus_transactions t JOIN loyalty_cards c ON c.id=t.card_id JOIN businesses b ON b.id=t.business_id
        WHERE c.user_id=$1 AND ($2::uuid IS NULL OR c.id=$2)
        ORDER BY t.created_at DESC,t.id DESC LIMIT 100`, [user, card]);
    },

    async issuePass(user, card, session) {
      return transaction(pool, async (db) => {
        const active = await one(db, `SELECT digest FROM sessions
          WHERE digest=$1 AND user_id=$2 AND expires_at>clock_timestamp() FOR KEY SHARE`,
          [session, user]);
        requireCondition(active, 401, 'Сеанс завершён. Войдите заново.');
        const owned = await one(db, `SELECT c.id FROM loyalty_cards c
          JOIN loyalty_programs p ON p.id=c.program_id JOIN businesses b ON b.id=p.business_id
          WHERE c.id=$1 AND c.user_id=$2 AND b.published FOR UPDATE OF c`, [card, user]);
        requireCondition(owned, 404, 'Карта недоступна для предъявления.');
        await db.query(`UPDATE card_passes SET used_at=clock_timestamp()
          WHERE card_id=$1 AND session_digest=$2 AND used_at IS NULL AND expires_at>clock_timestamp()`,
          [card, session]);
        const value = token();
        const record = await one(db, `INSERT INTO card_passes (digest,card_id,session_digest,expires_at)
          VALUES ($1,$2,$3,clock_timestamp()+interval '90 seconds') RETURNING expires_at`,
          [digest(value), card, session]);
        return { token: value, expiresAt: record.expires_at };
      });
    },
  };
}
