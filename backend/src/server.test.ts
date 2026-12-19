import { describe, expect, it, vi, afterAll } from 'vitest';
import { app, pool, shutdown } from './server.js';
import request from 'supertest';

afterAll(async () => { await shutdown(); });

describe('platform endpoints', () => {
  it('returns liveness without querying the database', async () => {
    const response = await request(app).get('/api/v1/health');
    expect(response.status).toBe(200);
    expect(response.body).toEqual({ data: { status: 'ok', service: 'netwatch-api' } });
  });
  it('returns readiness when the database responds', async () => {
    vi.spyOn(pool, 'query').mockResolvedValueOnce({ rows: [], command: 'SELECT', rowCount: 1, oid: 0, fields: [] } as never);
    const response = await request(app).get('/api/v1/ready');
    expect(response.status).toBe(200);
    expect(response.body.data.status).toBe('ready');
  });
  it('returns 503 without exposing database details', async () => {
    vi.spyOn(pool, 'query').mockRejectedValueOnce(new Error('secret connection detail'));
    const response = await request(app).get('/api/v1/ready');
    expect(response.status).toBe(503);
    expect(response.body).toEqual({ error: { code: 'DEPENDENCY_UNAVAILABLE', message: 'Database is unavailable.' } });
    expect(JSON.stringify(response.body)).not.toContain('secret connection detail');
  });
  it('returns a consistent unknown-route error', async () => {
    const response = await request(app).get('/api/v1/missing');
    expect(response.status).toBe(404);
    expect(response.body.error.code).toBe('NOT_FOUND');
  });
});
