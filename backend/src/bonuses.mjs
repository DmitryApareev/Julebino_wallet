import { digest, opaque } from './auth.mjs';
import { one, requireCondition, rows, transaction } from './db.mjs';

export async function verifyDiscount(pool, actor, business, pass) {
  requireCondition(opaque(pass), 400, 'Некорректный QR-код.');
  return transaction(pool, async db => {
    const program = await one(db, `SELECT b.discount FROM businesses b
      JOIN business_employees e ON e.business_id=b.id
      WHERE b.id=$1 AND e.user_id=$2 AND b.published FOR SHARE OF b,e`, [business, actor]);
    requireCondition(program, 403, 'Нет доступа к кассе.');
    requireCondition(program.discount != null, 409, 'У организации нет постоянной скидки.');
    const check = await one(db, `UPDATE card_passes q SET used_at=clock_timestamp()
      FROM loyalty_cards c JOIN loyalty_programs p ON p.id=c.program_id, sessions s
      WHERE q.digest=$1 AND q.card_id=c.id AND p.business_id=$2
      AND s.digest=q.session_digest AND s.user_id=c.user_id AND s.scope='member'
      AND q.used_at IS NULL AND q.expires_at>clock_timestamp() AND s.expires_at>clock_timestamp()
      RETURNING q.card_id`, [digest(pass), business]);
    requireCondition(check, 409, 'Код недействителен. Попросите обновить QR-код.');
    return one(db, `INSERT INTO discount_checks(business_id,employee_id,card_id,discount)
      VALUES ($1,$2,$3,$4) RETURNING id,discount`, [business,actor,check.card_id,program.discount]);
  });
}

export async function applyBonus(pool, actor, business, key, input) {
  const { pass, action, purchaseKopecks, points } = input;
  requireCondition(opaque(pass) && typeof key === 'string' && /^[\w-]{12,100}$/.test(key),
    400, 'Требуются код карты и уникальный ключ операции.');
  const value = action === 'earn' ? purchaseKopecks : points;
  requireCondition(['earn', 'redeem'].includes(action) && Number.isSafeInteger(value)
    && value > 0 && value <= 100_000_000, 400, 'Проверьте сумму и тип операции.');
  const fingerprint = digest(JSON.stringify([actor, pass, action, value]));
  return transaction(pool, async (db) => {
    // Business lock also serializes idempotency checks across different card codes.
    const businessRecord = await one(db, `SELECT b.id,b.published FROM businesses b
      JOIN business_employees e ON e.business_id=b.id WHERE b.id=$1 AND e.user_id=$2
      FOR UPDATE OF b FOR SHARE OF e`, [business, actor]);
    requireCondition(businessRecord, 403, 'Нет доступа к операциям организации.');
    const previous = await one(db, `SELECT id,amount,fingerprint FROM bonus_transactions
      WHERE business_id=$1 AND idempotency_key=$2`, [business, key]);
    if (previous) {
      requireCondition(previous.fingerprint === fingerprint, 409, 'Ключ уже связан с другой операцией.');
      return { id: previous.id, amount: previous.amount };
    }
    requireCondition(businessRecord.published, 403, 'Программа организации недоступна.');
    // Use the same card → pass lock order as QR issuance.
    const passHash = digest(pass);
    const card = await one(db, `SELECT c.id,c.user_id,b.discount,p.rate,p.minimum,p.expires_days
      FROM card_passes q JOIN loyalty_cards c ON c.id=q.card_id
      JOIN loyalty_programs p ON p.id=c.program_id JOIN businesses b ON b.id=p.business_id
      WHERE q.digest=$1 AND p.business_id=$2 FOR UPDATE OF c`, [passHash, business]);
    requireCondition(card, 409, 'Код недействителен для этой программы.');
    requireCondition(card.discount == null, 409, 'По этой карте действует постоянная скидка.');
    const used = await one(db, `UPDATE card_passes q SET used_at=clock_timestamp()
      FROM sessions s WHERE q.digest=$1 AND q.session_digest=s.digest
      AND s.expires_at > clock_timestamp() AND q.used_at IS NULL AND q.expires_at>clock_timestamp()
      RETURNING q.used_at`, [passHash]);
    requireCondition(used, 409, 'Код уже использован или истёк. Попросите новый код.');
    const amount = action === 'earn' ? Math.floor(value * card.rate / 10000) : -value;
    requireCondition(amount !== 0, 400, 'Сумма покупки слишком мала для начисления.');
    if (action === 'redeem') {
      requireCondition(value >= card.minimum, 400, 'Сумма ниже минимума списания.');
      const lots = await rows(db, `SELECT id,remaining FROM bonus_transactions WHERE card_id=$1
        AND remaining>0 AND (expires_at IS NULL OR expires_at>$2)
        ORDER BY expires_at NULLS LAST,created_at,id FOR UPDATE`, [card.id, used.used_at]);
      requireCondition(lots.reduce((total, lot) => total + lot.remaining, 0) >= value, 409, 'Недостаточно баллов.');
      let remaining = value;
      for (const lot of lots) {
        if (remaining === 0) break;
        const usedPoints = Math.min(remaining, lot.remaining);
        await db.query('UPDATE bonus_transactions SET remaining=remaining-$2 WHERE id=$1', [lot.id, usedPoints]);
        remaining -= usedPoints;
      }
    }
    const result = await one(db, `INSERT INTO bonus_transactions
      (card_id,business_id,employee_id,amount,remaining,expires_at,idempotency_key,fingerprint)
      VALUES ($1,$2,$3,$4,greatest($4,0),CASE WHEN $4>0 THEN $8::timestamptz+make_interval(days=>$5) END,$6,$7)
      RETURNING id,amount`,
      [card.id, business, actor, amount, card.expires_days, key, fingerprint, used.used_at]);
    await db.query('INSERT INTO audit_logs(actor_id,business_id,transaction_id,action) VALUES ($1,$2,$3,$4)',
      [actor, business, result.id, action]);
    await db.query(`INSERT INTO notifications(user_id,event,data)
      SELECT id,$2,jsonb_build_object('transactionId',$3::text) FROM users WHERE id=$1 AND notifications`,
      [card.user_id, action, result.id]);
    return result;
  });
}
