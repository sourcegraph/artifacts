-- Zoekt index generations published to object
-- storage, activated once enough webservers have prepared them.
-- Indexes end with tenant_id: dedicated instances connect as the table owner,
-- so row-level security adds no tenant_id predicate.

-- The latest and active index generation of each repository. A repository's
-- slot decides which webservers serve it. activation_seq is the tenant's
-- activation counter value at the generation's activation, so webservers can
-- follow activations in order. min_reader_version is the oldest Zoekt feature
-- version that reads the latest generation; it activates only once every
-- placement member reads it.
CREATE TABLE IF NOT EXISTS zoekt_generations (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    repo_id INTEGER NOT NULL REFERENCES repo(id) ON DELETE CASCADE,
    slot INTEGER NOT NULL CHECK (slot >= 0 AND slot < 1024),
    generation BIGINT NOT NULL CHECK (generation > 0),
    manifest_digest TEXT NOT NULL,
    manifest_key TEXT NOT NULL,
    min_reader_version INTEGER NOT NULL DEFAULT 0,
    published_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    active_generation BIGINT,
    active_manifest_digest TEXT,
    active_manifest_key TEXT,
    activated_at TIMESTAMP WITH TIME ZONE,
    activation_seq BIGINT,
    activation_readiness JSONB NOT NULL DEFAULT '{}'::jsonb,
    CONSTRAINT zoekt_generations_pkey PRIMARY KEY (repo_id, tenant_id),
    CONSTRAINT zoekt_generations_active_check CHECK (
        (active_generation IS NULL AND active_manifest_digest IS NULL AND active_manifest_key IS NULL AND activation_seq IS NULL)
        OR (
            active_generation IS NOT NULL AND active_generation > 0 AND active_generation <= generation
            AND active_manifest_digest IS NOT NULL AND active_manifest_key IS NOT NULL AND activation_seq IS NOT NULL
        )
    ),
    CONSTRAINT zoekt_generations_readiness_check CHECK (jsonb_typeof(activation_readiness) = 'object')
);

CREATE INDEX IF NOT EXISTS zoekt_generations_slot_idx
    ON zoekt_generations (slot, tenant_id);
CREATE INDEX IF NOT EXISTS zoekt_generations_pending_idx
    ON zoekt_generations (slot, tenant_id)
    WHERE active_generation IS DISTINCT FROM generation;
CREATE INDEX IF NOT EXISTS zoekt_generations_activation_seq_idx
    ON zoekt_generations (activation_seq, tenant_id);

ALTER TABLE zoekt_generations ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON zoekt_generations;
CREATE POLICY tenant_isolation_policy ON zoekt_generations AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- Each tenant's activation counter. An activation increments it in the same
-- statement and holds the row until it commits, so counter values become
-- visible in order and a follower never skips one.
CREATE TABLE IF NOT EXISTS zoekt_activation_counters (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    seq BIGINT NOT NULL DEFAULT 0,
    CONSTRAINT zoekt_activation_counters_pkey PRIMARY KEY (tenant_id)
);

ALTER TABLE zoekt_activation_counters ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON zoekt_activation_counters;
CREATE POLICY tenant_isolation_policy ON zoekt_activation_counters AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- The current process incarnation of each webserver. Readiness recorded by any
-- other incarnation of the webserver is fenced. feature_version is the Zoekt
-- feature version the incarnation reads.
CREATE TABLE IF NOT EXISTS zoekt_replica_sessions (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    replica TEXT NOT NULL CHECK (replica <> ''),
    incarnation TEXT NOT NULL CHECK (incarnation <> ''),
    feature_version INTEGER NOT NULL,
    registered_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT zoekt_replica_sessions_pkey PRIMARY KEY (replica, tenant_id)
);

ALTER TABLE zoekt_replica_sessions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON zoekt_replica_sessions;
CREATE POLICY tenant_isolation_policy ON zoekt_replica_sessions AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- Index jobs, a dbworker queue shaped like repo_update_jobs: each repository
-- has at most one job that is queued, processing or errored, and enqueuing a
-- repository that has one raises its priority instead of adding another.
CREATE TABLE IF NOT EXISTS zoekt_index_jobs (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    repo_id INTEGER NOT NULL REFERENCES repo(id) ON DELETE CASCADE,
    state TEXT NOT NULL DEFAULT 'queued',
    failure_message TEXT,
    queued_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    started_at TIMESTAMP WITH TIME ZONE,
    finished_at TIMESTAMP WITH TIME ZONE,
    process_after TIMESTAMP WITH TIME ZONE,
    num_resets INTEGER NOT NULL DEFAULT 0,
    num_failures INTEGER NOT NULL DEFAULT 0,
    last_heartbeat_at TIMESTAMP WITH TIME ZONE,
    execution_logs JSON[],
    worker_hostname TEXT NOT NULL DEFAULT '',
    cancel BOOLEAN NOT NULL DEFAULT FALSE,
    reason TEXT NOT NULL,
    priority INTEGER NOT NULL DEFAULT 0,
    phase TEXT
);

CREATE UNIQUE INDEX IF NOT EXISTS zoekt_index_jobs_one_concurrent_per_repo
    ON zoekt_index_jobs (repo_id, tenant_id)
    WHERE state IN ('queued', 'processing', 'errored');

CREATE INDEX IF NOT EXISTS zoekt_index_jobs_dequeue_order_idx
    ON zoekt_index_jobs (priority DESC, COALESCE(process_after, queued_at), id, tenant_id)
    WHERE state IN ('queued', 'errored');

CREATE INDEX IF NOT EXISTS zoekt_index_jobs_dequeue_idx
    ON zoekt_index_jobs (state, process_after);

ALTER TABLE zoekt_index_jobs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON zoekt_index_jobs;
CREATE POLICY tenant_isolation_policy ON zoekt_index_jobs AS PERMISSIVE FOR ALL TO PUBLIC
    USING (((SELECT (current_setting('app.current_tenant'::text) = 'workertenant'::text)) OR (tenant_id = (SELECT (NULLIF(current_setting('app.current_tenant'::text), 'workertenant'::text))::integer AS current_tenant))));

-- Finished index jobs, newest last.
CREATE TABLE IF NOT EXISTS zoekt_index_history (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    repo_id INTEGER NOT NULL REFERENCES repo(id) ON DELETE CASCADE,
    job_id BIGINT NOT NULL,
    reason TEXT NOT NULL,
    outcome TEXT NOT NULL CHECK (outcome IN ('published', 'restored', 'retired', 'unchanged', 'superseded', 'skipped', 'failed')),
    error TEXT,
    queued_at TIMESTAMP WITH TIME ZONE NOT NULL,
    started_at TIMESTAMP WITH TIME ZONE NOT NULL,
    finished_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    worker_hostname TEXT,
    generation BIGINT,
    branches JSONB NOT NULL DEFAULT '[]'::jsonb,
    phase_durations JSONB NOT NULL DEFAULT '{}'::jsonb,
    -- How a job that published shards built them (metadata: the latest
    -- generation's shards with new metadata), and why a repository built as
    -- a delta was built in full instead.
    build TEXT CHECK (build IN ('full', 'delta', 'metadata')),
    full_build_reason TEXT,
    -- When the job's search.index telemetry event was recorded.
    telemetry_exported_at TIMESTAMP WITH TIME ZONE,
    -- A failed job says why, and so does a skipped one.
    CONSTRAINT zoekt_index_history_valid_error CHECK ((outcome IN ('failed', 'skipped')) = (error IS NOT NULL))
);

-- One result per job, like repository_fetch_history: a retried job's latest
-- attempt replaces its earlier one.
CREATE UNIQUE INDEX IF NOT EXISTS zoekt_index_history_job_id
    ON zoekt_index_history (tenant_id, job_id);

CREATE INDEX IF NOT EXISTS zoekt_index_history_telemetry_unexported
    ON zoekt_index_history (id, tenant_id) WHERE telemetry_exported_at IS NULL;

CREATE INDEX IF NOT EXISTS zoekt_index_history_repo_idx
    ON zoekt_index_history (repo_id, id, tenant_id);

-- Lists finished jobs across repositories newest first. tenant_id is last
-- because single-tenant instances do not enable row-level security, so their
-- queries have no tenant_id condition to lead with.
CREATE INDEX IF NOT EXISTS zoekt_index_history_started_at
    ON zoekt_index_history (started_at DESC, id DESC, tenant_id);

ALTER TABLE zoekt_index_history ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON zoekt_index_history;
CREATE POLICY tenant_isolation_policy ON zoekt_index_history AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- Each repository's indexing state, like gitserver_repos' fetch state, which
-- schedules index jobs independently of how much history is kept.
ALTER TABLE zoekt_repos
    ADD COLUMN IF NOT EXISTS last_index_attempt_at TIMESTAMP WITH TIME ZONE,
    ADD COLUMN IF NOT EXISTS failed_index_attempts INTEGER NOT NULL DEFAULT 0,
    ADD COLUMN IF NOT EXISTS refs_indexed_at TIMESTAMP WITH TIME ZONE,
    ADD COLUMN IF NOT EXISTS index_corrupted_at TIMESTAMP WITH TIME ZONE;

COMMENT ON COLUMN zoekt_repos.last_index_attempt_at IS 'When the latest Zoekt index job finished.';
COMMENT ON COLUMN zoekt_repos.failed_index_attempts IS 'Index jobs that failed in a row; the reconciler backs off retrying for longer the more there are.';
COMMENT ON COLUMN zoekt_repos.refs_indexed_at IS 'When the latest index job that published or found the index current started. Refs that changed before then are indexed.';
COMMENT ON COLUMN zoekt_repos.index_corrupted_at IS 'When a webserver found the latest index generation missing or damaged. A repair job builds it again.';
