-- NetWatch initial PostgreSQL schema.
-- Draft baseline for first vertical slice. Apply through a migration runner.
-- The application may generate UUIDs; gen_random_uuid() is also used here.

BEGIN;

CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email TEXT NOT NULL,
  password_hash TEXT NOT NULL,
  display_name TEXT,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE UNIQUE INDEX users_email_lower_uq ON users (lower(email));

CREATE TABLE workspaces (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 120),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE workspace_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
  user_id UUID NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  role TEXT NOT NULL CHECK (role IN ('owner', 'admin', 'viewer')),
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (workspace_id, user_id)
);
CREATE INDEX workspace_members_user_idx ON workspace_members (user_id);

CREATE TABLE sites (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
  name TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 120),
  description TEXT,
  location_label TEXT,
  target_policy JSONB NOT NULL DEFAULT '{}'::jsonb,
  is_active BOOLEAN NOT NULL DEFAULT TRUE,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (id, workspace_id)
);
CREATE INDEX sites_workspace_idx ON sites (workspace_id, name);

CREATE TABLE agent_enrollment_tokens (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  site_id UUID NOT NULL REFERENCES sites(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL UNIQUE,
  expires_at TIMESTAMPTZ NOT NULL,
  consumed_at TIMESTAMPTZ,
  revoked_at TIMESTAMPTZ,
  created_by UUID REFERENCES users(id) ON DELETE SET NULL,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CHECK (expires_at > created_at)
);
CREATE INDEX enrollment_tokens_site_idx ON agent_enrollment_tokens (site_id, expires_at);

CREATE TABLE agents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  site_id UUID NOT NULL REFERENCES sites(id) ON DELETE RESTRICT,
  hostname TEXT NOT NULL CHECK (length(hostname) BETWEEN 1 AND 255),
  os TEXT NOT NULL CHECK (os IN ('linux', 'windows', 'macos', 'other')),
  os_version TEXT,
  architecture TEXT NOT NULL,
  agent_version TEXT NOT NULL,
  credential_hash TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'pending' CHECK (status IN ('pending', 'online', 'offline', 'disabled')),
  last_seen_at TIMESTAMPTZ,
  last_agent_time TIMESTAMPTZ,
  config_version INTEGER NOT NULL DEFAULT 1 CHECK (config_version >= 1),
  disabled_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (id, site_id)
);
CREATE INDEX agents_site_status_idx ON agents (site_id, status);
CREATE INDEX agents_last_seen_idx ON agents (last_seen_at);

CREATE TABLE monitors (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  site_id UUID NOT NULL,
  workspace_id UUID NOT NULL,
  agent_id UUID NOT NULL,
  name TEXT NOT NULL CHECK (length(trim(name)) BETWEEN 1 AND 120),
  type TEXT NOT NULL CHECK (type IN ('icmp', 'dns')),
  target TEXT NOT NULL CHECK (length(trim(target)) BETWEEN 1 AND 253),
  interval_seconds INTEGER NOT NULL DEFAULT 60 CHECK (interval_seconds BETWEEN 30 AND 3600),
  timeout_ms INTEGER NOT NULL DEFAULT 2000 CHECK (timeout_ms BETWEEN 100 AND 30000),
  config JSONB NOT NULL DEFAULT '{}'::jsonb,
  enabled BOOLEAN NOT NULL DEFAULT TRUE,
  config_version INTEGER NOT NULL DEFAULT 1 CHECK (config_version >= 1),
  last_status TEXT NOT NULL DEFAULT 'pending' CHECK (last_status IN ('pending', 'up', 'degraded', 'down', 'paused', 'unknown')),
  last_checked_at TIMESTAMPTZ,
  deleted_at TIMESTAMPTZ,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (id, agent_id),
  UNIQUE (id, workspace_id),
  CONSTRAINT monitor_site_workspace_consistency
    FOREIGN KEY (site_id, workspace_id) REFERENCES sites(id, workspace_id),
  CONSTRAINT monitor_agent_site_consistency
    FOREIGN KEY (agent_id, site_id) REFERENCES agents(id, site_id)
);
CREATE INDEX monitors_agent_enabled_idx ON monitors (agent_id, enabled) WHERE deleted_at IS NULL;
CREATE INDEX monitors_site_idx ON monitors (site_id) WHERE deleted_at IS NULL;

CREATE TABLE monitor_results (
  id UUID PRIMARY KEY, -- Generated once by agent; serves as idempotency key.
  monitor_id UUID NOT NULL,
  agent_id UUID NOT NULL,
  config_version INTEGER NOT NULL CHECK (config_version >= 1),
  monitor_type TEXT NOT NULL CHECK (monitor_type IN ('icmp', 'dns')),
  scheduled_at TIMESTAMPTZ NOT NULL,
  started_at TIMESTAMPTZ NOT NULL,
  completed_at TIMESTAMPTZ NOT NULL,
  measured_at TIMESTAMPTZ NOT NULL,
  received_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  success BOOLEAN NOT NULL,
  result_status TEXT NOT NULL CHECK (result_status IN ('success', 'failure', 'error')),
  duration_ms DOUBLE PRECISION CHECK (duration_ms IS NULL OR duration_ms >= 0),
  sample_count INTEGER CHECK (sample_count IS NULL OR sample_count >= 0),
  sent_count INTEGER CHECK (sent_count IS NULL OR sent_count >= 0),
  received_count INTEGER CHECK (received_count IS NULL OR received_count >= 0),
  packet_loss_pct DOUBLE PRECISION CHECK (packet_loss_pct IS NULL OR packet_loss_pct BETWEEN 0 AND 100),
  min_latency_ms DOUBLE PRECISION CHECK (min_latency_ms IS NULL OR min_latency_ms >= 0),
  avg_latency_ms DOUBLE PRECISION CHECK (avg_latency_ms IS NULL OR avg_latency_ms >= 0),
  median_latency_ms DOUBLE PRECISION CHECK (median_latency_ms IS NULL OR median_latency_ms >= 0),
  p95_latency_ms DOUBLE PRECISION CHECK (p95_latency_ms IS NULL OR p95_latency_ms >= 0),
  max_latency_ms DOUBLE PRECISION CHECK (max_latency_ms IS NULL OR max_latency_ms >= 0),
  rtt_variation_ms DOUBLE PRECISION CHECK (rtt_variation_ms IS NULL OR rtt_variation_ms >= 0),
  dns_response_code TEXT,
  error_code TEXT,
  details JSONB NOT NULL DEFAULT '{}'::jsonb,
  FOREIGN KEY (monitor_id, agent_id) REFERENCES monitors(id, agent_id) ON DELETE RESTRICT,
  CHECK (completed_at >= started_at),
  CHECK (received_count IS NULL OR sent_count IS NULL OR received_count <= sent_count)
);
CREATE INDEX monitor_results_monitor_time_idx ON monitor_results (monitor_id, measured_at DESC);
CREATE INDEX monitor_results_agent_received_idx ON monitor_results (agent_id, received_at DESC);
CREATE INDEX monitor_results_time_idx ON monitor_results (measured_at DESC);

CREATE TABLE incidents (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
  monitor_id UUID NOT NULL,
  fingerprint TEXT NOT NULL,
  severity TEXT NOT NULL CHECK (severity IN ('info', 'warning', 'critical')),
  status TEXT NOT NULL DEFAULT 'open' CHECK (status IN ('open', 'acknowledged', 'resolved')),
  title TEXT NOT NULL,
  summary TEXT,
  started_at TIMESTAMPTZ NOT NULL,
  acknowledged_at TIMESTAMPTZ,
  acknowledged_by UUID REFERENCES users(id) ON DELETE SET NULL,
  resolved_at TIMESTAMPTZ,
  resolved_by UUID REFERENCES users(id) ON DELETE SET NULL,
  trigger_evidence JSONB NOT NULL DEFAULT '{}'::jsonb,
  recovery_evidence JSONB,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
  CONSTRAINT incident_monitor_workspace_consistency
    FOREIGN KEY (monitor_id, workspace_id) REFERENCES monitors(id, workspace_id) ON DELETE RESTRICT
);
CREATE INDEX incidents_workspace_status_time_idx ON incidents (workspace_id, status, started_at DESC);
CREATE INDEX incidents_monitor_time_idx ON incidents (monitor_id, started_at DESC);
CREATE UNIQUE INDEX incidents_one_active_fingerprint_uq
  ON incidents (monitor_id, fingerprint)
  WHERE status IN ('open', 'acknowledged');

CREATE TABLE incident_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  incident_id UUID NOT NULL REFERENCES incidents(id) ON DELETE CASCADE,
  event_type TEXT NOT NULL CHECK (event_type IN ('opened', 'acknowledged', 'note_added', 'resolved', 'reopened')),
  actor_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  message TEXT,
  evidence JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX incident_events_incident_time_idx ON incident_events (incident_id, created_at);

CREATE TABLE audit_logs (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id UUID NOT NULL REFERENCES workspaces(id) ON DELETE CASCADE,
  actor_user_id UUID REFERENCES users(id) ON DELETE SET NULL,
  actor_agent_id UUID REFERENCES agents(id) ON DELETE SET NULL,
  action TEXT NOT NULL,
  resource_type TEXT NOT NULL,
  resource_id UUID,
  outcome TEXT NOT NULL CHECK (outcome IN ('success', 'failure')),
  request_id TEXT,
  metadata JSONB NOT NULL DEFAULT '{}'::jsonb,
  created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);
CREATE INDEX audit_logs_workspace_time_idx ON audit_logs (workspace_id, created_at DESC);

COMMIT;
