import { createHash, randomBytes, randomInt, scrypt as scryptCallback, timingSafeEqual } from 'node:crypto';
import { promisify } from 'node:util';
import type { Request, Response, NextFunction } from 'express';
import type { Pool, PoolClient } from 'pg';
import { config } from './config.js';

const scrypt = promisify(scryptCallback) as unknown as (password: string, salt: string, keylen: number, options: { N: number; r: number; p: number }) => Promise<Buffer>;
const SESSION_COOKIE = 'netwatch_session';
const SESSION_TTL_MS = 8 * 60 * 60 * 1000;
export type AuthUser = { id: string; email: string; displayName: string | null; role: 'owner' | 'admin' | 'viewer'; workspaceId: string | null };
export type AuthRequest = Request & { user?: AuthUser; sessionId?: string };

export async function hashPassword(password: string) {
  const salt = randomBytes(16).toString('hex');
  const derived = await scrypt(password, salt, 64, { N: 16384, r: 8, p: 1 }) as Buffer;
  return `scrypt$16384$8$1$${salt}$${derived.toString('hex')}`;
}
export async function verifyPassword(password: string, encoded: string) {
  const [, n, r, p, salt, expected] = encoded.split('$');
  if (!n || !r || !p || !salt || !expected) return false;
  const actual = await scrypt(password, salt, 64, { N: Number(n), r: Number(r), p: Number(p) }) as Buffer;
  const expectedBuffer = Buffer.from(expected, 'hex');
  return expectedBuffer.length === actual.length && timingSafeEqual(expectedBuffer, actual);
}
export function tokenHash(token: string) { return createHash('sha256').update(token).digest('hex'); }
export function createSessionCookie(res: Response, token: string) { res.cookie(SESSION_COOKIE, token, { httpOnly: true, sameSite: 'lax', secure: config.NODE_ENV === 'production', maxAge: SESSION_TTL_MS, path: '/' }); }
export function clearSessionCookie(res: Response) { res.clearCookie(SESSION_COOKIE, { httpOnly: true, sameSite: 'lax', secure: config.NODE_ENV === 'production', path: '/' }); }
export function getSessionToken(req: Request) { return req.cookies?.[SESSION_COOKIE] as string | undefined; }
export function isStateChanging(method: string) { return !['GET', 'HEAD', 'OPTIONS'].includes(method); }
export function csrfGuard(req: Request, res: Response, next: NextFunction) {
  if (isStateChanging(req.method) && config.NODE_ENV !== 'test') {
    const origin = req.get('origin');
    if (origin && !config.CORS_ALLOWED_ORIGINS.split(',').map((item) => item.trim()).includes(origin)) return res.status(403).json({ error: { code: 'CSRF_REJECTED', message: 'Request origin is not allowed.' } });
  }
  next();
}
export function requireAuth(pool: Pool) {
  return async (req: AuthRequest, res: Response, next: NextFunction) => {
    const token = getSessionToken(req);
    if (!token) return res.status(401).json({ error: { code: 'AUTH_REQUIRED', message: 'Authentication is required.' } });
    try {
      const result = await pool.query(`SELECT u.id, u.email, u.display_name, ws.id AS workspace_id, wm.role, s.id AS session_id
        FROM user_sessions s JOIN users u ON u.id = s.user_id
        LEFT JOIN workspace_members wm ON wm.user_id = u.id
        LEFT JOIN workspaces ws ON ws.id = wm.workspace_id
        WHERE s.token_hash = $1 AND s.revoked_at IS NULL AND s.expires_at > now() AND u.is_active = true
        ORDER BY wm.created_at LIMIT 1`, [tokenHash(token)]);
      if (!result.rowCount) return res.status(401).json({ error: { code: 'AUTH_REQUIRED', message: 'Authentication is required.' } });
      const row = result.rows[0];
      req.user = { id: row.id, email: row.email, displayName: row.display_name, role: row.role, workspaceId: row.workspace_id };
      req.sessionId = row.session_id;
      await pool.query('UPDATE user_sessions SET last_seen_at = now() WHERE id = $1', [row.session_id]);
      next();
    } catch (error) { next(error); }
  };
}
export function requireRole(...roles: AuthUser['role'][]) { return (req: AuthRequest, res: Response, next: NextFunction) => req.user && roles.includes(req.user.role) ? next() : res.status(403).json({ error: { code: 'FORBIDDEN', message: 'You do not have permission for this action.' } }); }
export async function createSession(client: Pick<PoolClient, 'query'>, userId: string) {
  const token = randomBytes(32).toString('base64url');
  await client.query('INSERT INTO user_sessions(user_id, token_hash, expires_at) VALUES ($1, $2, $3)', [userId, tokenHash(token), new Date(Date.now() + SESSION_TTL_MS)]);
  return token;
}
export const loginLimiter = new Map<string, { count: number; resetAt: number }>();
export function checkLoginLimit(key: string) { const now = Date.now(); const current = loginLimiter.get(key); if (!current || current.resetAt <= now) { loginLimiter.set(key, { count: 1, resetAt: now + 15 * 60 * 1000 }); return true; } current.count += 1; return current.count <= 10; }
export { SESSION_COOKIE };
