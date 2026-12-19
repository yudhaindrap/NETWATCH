import { readFile, readdir } from 'node:fs/promises';
import path from 'node:path';
import { fileURLToPath } from 'node:url';
import { Pool } from 'pg';
import { config } from './config.js';

export const migrationDirectory = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '../../database');
export async function discoverMigrations(directory = migrationDirectory) {
  return (await readdir(directory)).filter((file) => /^\d+_[^/]+\.sql$/.test(file)).sort((a, b) => a.localeCompare(b, undefined, { numeric: true }));
}
export async function runMigrations(pool: Pick<Pool, 'query' | 'connect'>, directory = migrationDirectory) {
  await pool.query('CREATE TABLE IF NOT EXISTS schema_migrations (version TEXT PRIMARY KEY, applied_at TIMESTAMPTZ NOT NULL DEFAULT now())');
  for (const file of await discoverMigrations(directory)) {
    const version = file.split('_', 1)[0];
    const existing = await pool.query('SELECT 1 FROM schema_migrations WHERE version = $1', [version]);
    if (existing.rowCount) continue;
    const client = await pool.connect();
    try {
      await client.query('BEGIN');
      await client.query(await readFile(path.join(directory, file), 'utf8'));
      await client.query('INSERT INTO schema_migrations(version) VALUES ($1)', [version]);
      await client.query('COMMIT');
      console.log(`Applied ${file}`);
    } catch (error) {
      await client.query('ROLLBACK');
      throw new Error(`Migration ${file} failed: ${error instanceof Error ? error.message : 'unknown database error'}`);
    } finally { client.release(); }
  }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const pool = new Pool({ connectionString: config.DATABASE_URL });
  try { await runMigrations(pool); } catch (error) { console.error(error instanceof Error ? error.message : error); process.exitCode = 1; } finally { await pool.end(); }
}

