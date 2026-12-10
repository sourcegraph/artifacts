-- The output attempt of an execd job. Each dequeue starts a new attempt, and
-- the job's objects are stored under its attempt. A worker that lost the job
-- cannot record steps for it.
ALTER TABLE batch_spec_workspace_execution_jobs ADD COLUMN IF NOT EXISTS output_attempt UUID;

COMMENT ON COLUMN batch_spec_workspace_execution_jobs.output_attempt IS 'Current execd output attempt. Only this attempt can record steps of the job.';

-- Metadata of the steps of execd jobs in the execd format. It replaces the
-- metadata that inline jobs derive from their execution logs. Command output
-- and results stay in objects, which the rows name.
CREATE TABLE IF NOT EXISTS batch_spec_workspace_execution_job_steps (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    job_id BIGINT NOT NULL REFERENCES batch_spec_workspace_execution_jobs (id) ON DELETE CASCADE,
    output_attempt UUID NOT NULL,
    step_index INTEGER NOT NULL,
    skipped BOOLEAN NOT NULL DEFAULT FALSE,
    started_at TIMESTAMP WITH TIME ZONE,
    finished_at TIMESTAMP WITH TIME ZONE,
    exit_code INTEGER,
    failure_message TEXT,
    environment JSONB,
    object_prefix TEXT NOT NULL,
    stdout_bytes BIGINT,
    stderr_bytes BIGINT,
    index_bytes BIGINT,
    cache_key TEXT,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT batch_spec_workspace_execution_job_steps_step_key UNIQUE (tenant_id, job_id, output_attempt, step_index)
);

ALTER TABLE batch_spec_workspace_execution_job_steps ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON batch_spec_workspace_execution_job_steps;
CREATE POLICY tenant_isolation_policy ON batch_spec_workspace_execution_job_steps AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

COMMENT ON TABLE batch_spec_workspace_execution_job_steps IS 'Redacted step metadata of execd jobs, one row per step of an output attempt. Output is in objects under object_prefix.';
COMMENT ON COLUMN batch_spec_workspace_execution_job_steps.environment IS 'Redacted environment of the step. NULL when the worker did not record it.';
COMMENT ON COLUMN batch_spec_workspace_execution_job_steps.object_prefix IS 'Object key prefix of the step output, written before any upload.';
COMMENT ON COLUMN batch_spec_workspace_execution_job_steps.stdout_bytes IS 'Size of the redacted stdout object. NULL when it was not uploaded.';
COMMENT ON COLUMN batch_spec_workspace_execution_job_steps.cache_key IS 'Key of the step''s entry in batch_changes_execd_step_cache_entries. NULL when the step has no result.';

-- Cached step results in the execd format. The result is in an object; the
-- row only names it. A missing row or object is a cache miss.
CREATE TABLE IF NOT EXISTS batch_changes_execd_step_cache_entries (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    user_id INTEGER NOT NULL REFERENCES users (id) ON DELETE CASCADE DEFERRABLE,
    key TEXT NOT NULL,
    result_object_key TEXT NOT NULL,
    result_bytes BIGINT NOT NULL,
    version INTEGER NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    last_used_at TIMESTAMP WITH TIME ZONE,
    CONSTRAINT batch_changes_execd_step_cache_entries_user_id_key_unique UNIQUE (tenant_id, user_id, key)
);

CREATE INDEX IF NOT EXISTS batch_changes_execd_step_cache_entries_result_object_key_idx
    ON batch_changes_execd_step_cache_entries (tenant_id, result_object_key);

ALTER TABLE batch_changes_execd_step_cache_entries ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON batch_changes_execd_step_cache_entries;
CREATE POLICY tenant_isolation_policy ON batch_changes_execd_step_cache_entries AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

COMMENT ON TABLE batch_changes_execd_step_cache_entries IS 'Cached step results of batch specs in the execd format. Each row names the object that holds the redacted result.';

-- The latest cached step that resolution found for a workspace of a spec in
-- the execd format. The job reads the result through the cache entry, and
-- runs all steps when the entry or its object is gone.
ALTER TABLE batch_spec_workspaces ADD COLUMN IF NOT EXISTS execd_cached_step_index INTEGER;
ALTER TABLE batch_spec_workspaces ADD COLUMN IF NOT EXISTS execd_cached_step_key TEXT;

COMMENT ON COLUMN batch_spec_workspaces.execd_cached_step_key IS 'Cache key of the latest cached step in batch_changes_execd_step_cache_entries, for specs in the execd format. NULL when no step is cached.';
