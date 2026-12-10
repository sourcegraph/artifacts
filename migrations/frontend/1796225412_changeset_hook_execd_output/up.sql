ALTER TABLE changeset_hook_event_jobs
    ADD COLUMN IF NOT EXISTS execution_backend TEXT NOT NULL DEFAULT 'executor',
    ADD COLUMN IF NOT EXISTS output_format TEXT NOT NULL DEFAULT 'inline',
    ADD COLUMN IF NOT EXISTS output_attempt UUID;

CREATE OR REPLACE VIEW changeset_hook_event_executor_jobs WITH (security_invoker = true) AS
SELECT * FROM changeset_hook_event_jobs WHERE execution_backend = 'executor';

CREATE OR REPLACE VIEW changeset_hook_event_execd_jobs WITH (security_invoker = true) AS
SELECT * FROM changeset_hook_event_jobs WHERE execution_backend = 'execd';

CREATE TABLE IF NOT EXISTS changeset_hook_event_job_steps (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    job_id BIGINT NOT NULL REFERENCES changeset_hook_event_jobs (id) ON DELETE CASCADE,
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
    result_bytes BIGINT,
    cache_key TEXT,
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT changeset_hook_event_job_steps_step_key UNIQUE (tenant_id, job_id, output_attempt, step_index)
);

ALTER TABLE changeset_hook_event_job_steps ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON changeset_hook_event_job_steps;
CREATE POLICY tenant_isolation_policy ON changeset_hook_event_job_steps AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

COMMENT ON TABLE changeset_hook_event_job_steps IS 'Redacted hook step metadata. Output and results are objects under object_prefix.';
COMMENT ON COLUMN changeset_hook_event_job_steps.cache_key IS 'Always NULL for hooks. Retained for shared step storage queries.';
COMMENT ON COLUMN changeset_hook_event_job_steps.result_bytes IS 'Size of the uploaded result, or NULL when there is no result. Hook results are not cached.';
