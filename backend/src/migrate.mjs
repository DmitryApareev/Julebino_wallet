import { readFile } from 'node:fs/promises';
import pg from 'pg';
import { one, transaction } from './db.mjs';

if (!process.env.DATABASE_URL) throw new Error('DATABASE_URL is required');
const pool = new pg.Pool({ connectionString: process.env.DATABASE_URL });
try {
  await transaction(pool, async (db) => {
    await db.query('SELECT pg_advisory_xact_lock(914562301)');
    await db.query('CREATE TABLE IF NOT EXISTS schema_migrations (version text PRIMARY KEY)');
    for (const version of ['001_initial', '002_discount_catalog', '003_checkout']) {
      if (await one(db, 'SELECT version FROM schema_migrations WHERE version=$1', [version])) continue;
      await db.query(await readFile(new URL('../migrations/' + version + '.sql', import.meta.url), 'utf8'));
      await db.query('INSERT INTO schema_migrations VALUES ($1)', [version]);
    }
  });
} finally {
  await pool.end();
}
