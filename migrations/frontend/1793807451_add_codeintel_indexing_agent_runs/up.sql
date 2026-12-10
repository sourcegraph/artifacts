CREATE TABLE IF NOT EXISTS codeintel_indexing_agent_runs (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,

    repository_id INTEGER NOT NULL REFERENCES repo(id) ON DELETE CASCADE,
    commit TEXT,
    triggered_by_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
    agent_version INTEGER,
    model TEXT,

    outcome TEXT,
    summary TEXT,
    intervention_kind TEXT,
    intervention_details TEXT,
    needed_secrets TEXT[] NOT NULL DEFAULT '{}',
    saved_configuration TEXT,
    index_attempts INTEGER NOT NULL DEFAULT 0,

    -- Standard workerutil columns.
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

    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE codeintel_indexing_agent_runs IS 'One row per run of the auto-indexing configuration agent for a repository. The table doubles as its own dbworker queue: each row is both the job and its result.';
COMMENT ON COLUMN codeintel_indexing_agent_runs.commit IS 'The commit the agent worked against; resolved when the run starts.';
COMMENT ON COLUMN codeintel_indexing_agent_runs.agent_version IS 'The version of the agent (prompt, tools, and model selection; see indexingagent.AgentVersion) that processed the run. NULL until the run starts.';
COMMENT ON COLUMN codeintel_indexing_agent_runs.model IS 'The model ref the agent was declared to use for the run, for example openai::responses-v1::gpt-6-luna. NULL until the run starts.';
COMMENT ON COLUMN codeintel_indexing_agent_runs.outcome IS 'The agent''s result, NULL until it finishes. One of configured, needs_intervention, gave_up (validated in Go).';
COMMENT ON COLUMN codeintel_indexing_agent_runs.summary IS 'The agent''s explanation of what it did and found, written for an administrator.';
COMMENT ON COLUMN codeintel_indexing_agent_runs.intervention_kind IS 'Set when outcome is needs_intervention. One of missing_secrets, unsupported_project, indexer_failure, other (validated in Go).';
COMMENT ON COLUMN codeintel_indexing_agent_runs.intervention_details IS 'What the administrator must do, when outcome is needs_intervention.';
COMMENT ON COLUMN codeintel_indexing_agent_runs.needed_secrets IS 'Names (never values) of executor secrets the agent determined the repository''s index jobs need but that are not configured.';
COMMENT ON COLUMN codeintel_indexing_agent_runs.saved_configuration IS 'The configuration the agent wrote to lsif_index_configuration, when outcome is configured.';
COMMENT ON COLUMN codeintel_indexing_agent_runs.index_attempts IS 'Number of index jobs the agent executed on executors during the run.';

ALTER TABLE codeintel_indexing_agent_runs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON codeintel_indexing_agent_runs;
CREATE POLICY tenant_isolation_policy ON codeintel_indexing_agent_runs
    USING (
        (SELECT current_setting('app.current_tenant'::text) = 'workertenant')
        OR tenant_id = (SELECT NULLIF(current_setting('app.current_tenant'::text), 'workertenant')::integer AS current_tenant)
    );

-- At most one live run per repository.
CREATE UNIQUE INDEX IF NOT EXISTS codeintel_indexing_agent_runs_active_repository_key
    ON codeintel_indexing_agent_runs (tenant_id, repository_id)
    WHERE state IN ('queued', 'processing', 'errored');

-- Latest run per repository, and the admin "needs intervention" list.
CREATE INDEX IF NOT EXISTS codeintel_indexing_agent_runs_repository_id_idx
    ON codeintel_indexing_agent_runs (tenant_id, repository_id, id DESC);
CREATE INDEX IF NOT EXISTS codeintel_indexing_agent_runs_outcome_idx
    ON codeintel_indexing_agent_runs (tenant_id, outcome, id DESC);

-- Dequeue index for the dbworker.
CREATE INDEX IF NOT EXISTS codeintel_indexing_agent_runs_dequeue_idx
    ON codeintel_indexing_agent_runs USING btree (tenant_id, state, process_after, queued_at, id)
    WHERE (state = ANY (ARRAY['queued'::text, 'errored'::text]));

CREATE TABLE IF NOT EXISTS codeintel_indexing_agent_run_steps (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,

    run_id BIGINT NOT NULL REFERENCES codeintel_indexing_agent_runs(id) ON DELETE CASCADE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    tool TEXT,
    summary TEXT NOT NULL,
    index_job_id INTEGER
);

COMMENT ON TABLE codeintel_indexing_agent_run_steps IS 'Append-only record of the steps an agent run took (tool calls and their results) for display in the admin UI; not the raw model transcript. One row per step rather than a JSONB array on the run so appending never rewrites the whole transcript.';
COMMENT ON COLUMN codeintel_indexing_agent_run_steps.tool IS 'The tool the agent called, or NULL for the run''s own bookkeeping lines.';
COMMENT ON COLUMN codeintel_indexing_agent_run_steps.summary IS 'A short human-readable description of the step and its result.';
COMMENT ON COLUMN codeintel_indexing_agent_run_steps.index_job_id IS 'The lsif_indexes row this step executed, if any. Not a foreign key: index jobs are deleted on their own schedule.';

ALTER TABLE codeintel_indexing_agent_run_steps ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON codeintel_indexing_agent_run_steps;
CREATE POLICY tenant_isolation_policy ON codeintel_indexing_agent_run_steps AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- Steps of a run in order.
CREATE INDEX IF NOT EXISTS codeintel_indexing_agent_run_steps_run_id_idx
    ON codeintel_indexing_agent_run_steps (tenant_id, run_id, id);

-- Record which agent run wrote a repository's index configuration, so the UI
-- can tell administrators the configuration was not written by a person, and
-- which version of the agent produced it, so later agent versions can re-run
-- on repositories configured by older ones.
ALTER TABLE lsif_index_configuration
    ADD COLUMN IF NOT EXISTS indexing_agent_run_id BIGINT REFERENCES codeintel_indexing_agent_runs(id) ON DELETE SET NULL;

COMMENT ON COLUMN lsif_index_configuration.indexing_agent_run_id IS 'The auto-indexing configuration agent run that wrote data, or NULL when an administrator wrote it. Saving through the admin API always clears it.';
