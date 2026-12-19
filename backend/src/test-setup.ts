process.env.NODE_ENV = 'test';
process.env.DATABASE_URL ??= 'postgresql://test:test@127.0.0.1:5432/test';
process.env.SESSION_SECRET ??= 'test-session-secret-that-is-long-enough-123';
process.env.AGENT_TOKEN_PEPPER ??= 'test-agent-pepper-that-is-long-enough-123';
