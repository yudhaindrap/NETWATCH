import express, { type ErrorRequestHandler } from 'express';
import cookieParser from 'cookie-parser';
import { Pool } from 'pg';
import { config } from './config.js';
import { csrfGuard } from './auth.js';
import { createAuthRouter } from './routes/auth.js';
import { createWorkspaceRouter } from './routes/workspaces.js';
import { createSiteRouter } from './routes/sites.js';

export const pool = new Pool({ connectionString: config.DATABASE_URL, max: 10 });
export const app = express();
app.disable('x-powered-by');
app.use(express.json({ limit: '1mb' }));
app.use(cookieParser());
app.use(csrfGuard);
app.get('/api/v1/health', (_req, res) => res.json({ data: { status: 'ok', service: 'netwatch-api' } }));
app.use('/api/v1/auth', createAuthRouter(pool));
app.use('/api/v1/workspaces', createWorkspaceRouter(pool));
app.use('/api/v1/sites', createSiteRouter(pool));
app.get('/api/v1/ready', async (_req, res) => {
  try { await pool.query('SELECT 1'); res.json({ data: { status: 'ready', database: 'ok' } }); }
  catch { res.status(503).json({ error: { code: 'DEPENDENCY_UNAVAILABLE', message: 'Database is unavailable.' } }); }
});
app.use((_req, res) => res.status(404).json({ error: { code: 'NOT_FOUND', message: 'Route not found.' } }));
const errorHandler: ErrorRequestHandler = (_error, _req, res, _next) => res.status(500).json({ error: { code: 'INTERNAL_ERROR', message: 'An unexpected error occurred.' } });
app.use(errorHandler);

export function startServer() { return app.listen(config.PORT, () => console.log(JSON.stringify({ event: 'api.started', port: config.PORT }))); }
export async function shutdown() { await pool.end(); }
if (config.NODE_ENV !== 'test') {
  const server = startServer();
  const close = async () => { server.close(); await shutdown(); };
  process.once('SIGINT', close);
  process.once('SIGTERM', close);
}
