ALTER TABLE batch_change_agents
    ADD COLUMN IF NOT EXISTS lifecycle_state TEXT NOT NULL DEFAULT 'in_progress',
    ADD COLUMN IF NOT EXISTS lifecycle_changed_at TIMESTAMP WITH TIME ZONE,
    ADD COLUMN IF NOT EXISTS lifecycle_changed_by_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    ADD COLUMN IF NOT EXISTS lifecycle_revision BIGINT NOT NULL DEFAULT 0;

COMMENT ON COLUMN batch_change_agents.lifecycle_state IS
    'Human-declared lifecycle: in_progress, completed, or archived. Independent of observed activity, stopped_at, and deleted_at.';
COMMENT ON COLUMN batch_change_agents.lifecycle_revision IS
    'Monotonic revision for optimistic concurrency on lifecycle declarations. Zero with NULL actor/time means no declaration has been made.';

-- One durable shutdown operation can span Complete followed by Archive.
-- Its revision identifies the declaration that first requested cleanup, not
-- necessarily the agent's current lifecycle revision.
CREATE TABLE IF NOT EXISTS batch_change_agent_cleanup_jobs (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    agent_id INTEGER NOT NULL REFERENCES batch_change_agents(id) ON DELETE CASCADE,
    lifecycle_revision BIGINT NOT NULL,
    requested_by_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,

    state TEXT NOT NULL DEFAULT 'queued',
    queued_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    started_at TIMESTAMP WITH TIME ZONE,
    finished_at TIMESTAMP WITH TIME ZONE,
    process_after TIMESTAMP WITH TIME ZONE,
    num_resets INTEGER NOT NULL DEFAULT 0,
    num_failures INTEGER NOT NULL DEFAULT 0,
    last_heartbeat_at TIMESTAMP WITH TIME ZONE,
    execution_logs JSON[],
    worker_hostname TEXT NOT NULL DEFAULT '',
    failure_message TEXT,
    cancel BOOLEAN NOT NULL DEFAULT FALSE,

    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),

    UNIQUE (tenant_id, agent_id, lifecycle_revision)
);

COMMENT ON TABLE batch_change_agent_cleanup_jobs IS
    'Durable lifecycle cleanup intent: cancel and drain work and close all associated open/draft changesets. completed means effects are confirmed settled, not merely enqueued. Retain operations referenced by closure provenance.';

-- Include processing and failed/canceled jobs: neither retry nor terminal
-- failure settles cleanup or permits a competing operation for this agent.
CREATE UNIQUE INDEX IF NOT EXISTS batch_change_agent_cleanup_jobs_unsettled_idx
    ON batch_change_agent_cleanup_jobs (tenant_id, agent_id)
    WHERE state <> 'completed';
CREATE INDEX IF NOT EXISTS batch_change_agent_cleanup_jobs_agent_id_idx
    ON batch_change_agent_cleanup_jobs (agent_id, id, tenant_id);
CREATE INDEX IF NOT EXISTS batch_change_agent_cleanup_jobs_dequeue_idx
    ON batch_change_agent_cleanup_jobs (queued_at, id, tenant_id)
    WHERE state IN ('queued', 'errored');

ALTER TABLE batch_change_agent_cleanup_jobs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON batch_change_agent_cleanup_jobs;
CREATE POLICY tenant_isolation_policy ON batch_change_agent_cleanup_jobs AS PERMISSIVE FOR ALL TO PUBLIC
    USING (
        (SELECT current_setting('app.current_tenant') = 'workertenant')
        OR tenant_id = (SELECT NULLIF(current_setting('app.current_tenant'), 'workertenant')::integer AS current_tenant)
    );

ALTER TABLE batch_changes
    ADD COLUMN IF NOT EXISTS closed_by_agent_cleanup_id BIGINT REFERENCES batch_change_agent_cleanup_jobs(id) ON DELETE SET NULL;

COMMENT ON COLUMN batch_changes.closed_by_agent_cleanup_id IS
    'Cleanup operation that closed this batch change. Independent close/reopen operations must clear this marker before lifecycle Restore is enabled. Does not authorize reopening code-host changesets.';
