import { editBusiness, editableBusinesses } from './business.mjs';
import { createServer } from 'node:http';
import { isIP } from 'node:net';
import { auth } from './auth.mjs';
import { applyBonus, verifyDiscount } from './bonuses.mjs';
import { ApiError, requireCondition } from './db.mjs';
import { uuid, wallet } from './wallet.mjs';

async function body(req) {
  requireCondition(req.headers['content-type']?.split(';')[0].trim() === 'application/json',
    415, 'Отправьте запрос в формате JSON.');
  const chunks = [];
  let length = 0;
  for await (const chunk of req.iterator({ destroyOnReturn: false })) {
    length += chunk.length;
    requireCondition(length <= 65536, 413, 'Запрос слишком велик.');
    chunks.push(chunk);
  }
  let parsed;
  try { parsed = JSON.parse(Buffer.concat(chunks).toString('utf8')); } catch {
    throw new ApiError(400, 'Не удалось прочитать JSON.');
  }
  requireCondition(parsed && typeof parsed === 'object' && !Array.isArray(parsed), 400, 'Ожидается объект JSON.');
  return parsed;
}

function limiter() {
  const counters = new Map();
  const period = 60_000;
  const timer = setInterval(() => {
    const now = Date.now();
    for (const [key, value] of counters) if (value.until <= now) counters.delete(key);
  }, period);
  timer.unref();
  return {
    stop: () => clearInterval(timer),
    use(key, allowed) {
      let bucket = counters.get(key);
      if (!bucket || bucket.until <= Date.now()) {
        requireCondition(counters.size < 25000 || counters.has(key), 503, 'Сервер перегружен.');
        bucket = { count: 0, until: Date.now() + period };
        counters.set(key, bucket);
      }
      requireCondition(++bucket.count <= allowed, 429, 'Слишком много запросов. Попробуйте позже.');
    },
  };
}

export function createApi(pool, options) {
  const authService = auth(pool, options);
  const walletService = wallet(pool);
  const rate = limiter();
  function ip(req) {
    const peer = req.socket.remoteAddress;
    const forwarded = req.headers['x-real-ip'];
    return options.trustLoopbackProxy &&
      ['127.0.0.1', '::1', '::ffff:127.0.0.1'].includes(peer) &&
      typeof forwarded === 'string' && isIP(forwarded) ? forwarded : peer;
  }
  const routes = [
    ['GET', /^\/health$/, null, async () => { await pool.query('SELECT id FROM discount_checks LIMIT 0'); return { status: 'ok' }; }],
    ['POST', /^\/v1\/(staff\/)?auth\/code$/, null, async ({ req, match }) => {
      rate.use('code:' + ip(req), 8);
      const { phone, channel } = await body(req);
      return authService.requestCode(phone, match[1] ? 'staff' : 'member', channel);
    }],
    ['POST', /^\/v1\/(staff\/)?auth\/verify$/, null, async ({ req, match }) => {
      rate.use('verify:' + ip(req), 30);
      const { phone, code } = await body(req);
      return authService.verify(phone, code, match[1] ? 'staff' : 'member');
    }],
    ['DELETE', /^\/v1\/session$/, 'any', async ({ actor }) => {
      await pool.query('DELETE FROM sessions WHERE digest=$1', [actor.hash]);
    }],
    ['DELETE', /^\/v1\/account$/, 'member', ({actor}) => walletService.removeAccount(actor.user_id,actor.hash)],
    ['GET', /^\/v1\/wallet$/, 'member', ({ actor }) => walletService.snapshot(actor.user_id)],
    ['PUT', /^\/v1\/profile$/, 'member', async ({ req, actor }) => walletService.profile(actor.user_id, await body(req))],
    ['PUT', /^\/v1\/cards\/order$/, 'member', async ({ req, actor }) =>
      walletService.reorder(actor.user_id, (await body(req)).ids)],
    ['PUT', /^\/v1\/admin\/users\/([^/]+)\/cards$/, 'admin', async ({ req, actor, id }) => {
      requireCondition(actor.role === 'admin', 403, 'Требуются права администратора.');
      const { businessId } = await body(req);
      requireCondition(uuid(businessId), 400, 'Некорректный идентификатор организации.');
      const user = await pool.query('SELECT id FROM users WHERE id=$1', [id()]);
      requireCondition(user.rows.length, 404, 'Пользователь не найден.');
      return walletService.add(id(), businessId);
    }],
    ['GET', /^\/v1\/staff\/businesses$/, 'staff', ({ actor }) => editableBusinesses(pool, actor.user_id)],
    ['PUT', /^\/v1\/staff\/businesses\/([^/]+)$/, 'staff', async ({ req, actor, id }) =>
      editBusiness(pool, actor.user_id, id(), await body(req))],
    ['PUT', /^\/v1\/favorites\/([^/]+)$/, 'member', async ({ req, actor, id }) =>
      walletService.favorite(actor.user_id, id(), (await body(req)).value)],
    ['GET', /^\/v1\/operations$/, 'member', ({ actor }) => walletService.operations(actor.user_id, null)],
    ['GET', /^\/v1\/cards\/([^/]+)\/operations$/, 'member', ({ actor, id }) =>
      walletService.operations(actor.user_id, id())],
    ['POST', /^\/v1\/cards\/([^/]+)\/pass$/, 'member', ({ actor, id }) => {
      rate.use('pass:' + actor.user_id, 30);
      return walletService.issuePass(actor.user_id, id(), actor.hash);
    }],
    ['POST', /^\/v1\/staff\/businesses\/([^/]+)\/transactions$/, 'staff', async ({ req, actor, id }) =>
      applyBonus(pool, actor.user_id, id(), req.headers['idempotency-key'], await body(req))],
    ['POST', /^\/v1\/staff\/businesses\/([^/]+)\/discount-checks$/, 'staff', async ({ req, actor, id }) => {
      rate.use('checkout:' + actor.user_id, 60);
      return verifyDiscount(pool, actor.user_id, id(), (await body(req)).pass);
    }],
    ['GET', /^\/v1\/admin\/audit$/, 'admin', async ({ actor }) => {
      requireCondition(actor.role === 'admin', 403, 'Требуются права администратора.');
      return (await pool.query(`SELECT id,actor_id,business_id,transaction_id,action,created_at
        FROM audit_logs ORDER BY id DESC LIMIT 100`)).rows;
    }],
  ];

  const server = createServer({ requestTimeout: 15_000, headersTimeout: 10_000 }, async (req, res) => {
    res.setHeader('Content-Type', 'application/json; charset=utf-8');
    res.setHeader('Cache-Control', 'no-store');
    res.setHeader('X-Content-Type-Options', 'nosniff');
    try {
      const url = new URL(req.url, 'http://localhost');
      const matchRoute = routes.find(([method, pattern]) => req.method === method && pattern.test(url.pathname));
      requireCondition(matchRoute, 404, 'Этот маршрут недоступен.');
      const [, pattern, scope, handler] = matchRoute;
      const match = pattern.exec(url.pathname);
      const actor = scope ? await authService.authenticate(req.headers.authorization) : null;
      if (actor) {
        requireCondition(scope === 'any' || actor.scope === (scope === 'admin' ? 'staff' : scope),
          403, 'Недостаточно прав.');
        rate.use('session:' + actor.hash, 180);
      }
      const id = () => {
        requireCondition(uuid(match[1]), 400, 'Некорректный идентификатор.');
        return match[1];
      };
      const data = await handler({ req, actor, match, id });
      res.statusCode = data === undefined ? 204 : 200;
      res.end(data === undefined ? undefined : JSON.stringify(data));
    } catch (error) {
      res.statusCode = error instanceof ApiError ? error.status : 500;
      if (res.statusCode === 500) console.error('Request failed', error.code ?? error.name);
      res.end(JSON.stringify({ error: res.statusCode === 500 ? 'Внутренняя ошибка сервера.' : error.message }));
    }
  });
  server.on('close', rate.stop);
  return server;
}
