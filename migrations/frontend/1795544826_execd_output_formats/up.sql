-- The format in which resolution looks up and saves the cached step results
-- of the batch spec's workspaces. Resolution selects it once. NULL means that
-- resolution has not selected a format; such specs use the inline format.
ALTER TABLE batch_specs ADD COLUMN IF NOT EXISTS resolution_execution_format TEXT;
ALTER TABLE batch_specs DROP CONSTRAINT IF EXISTS batch_specs_resolution_execution_format_check;
ALTER TABLE batch_specs ADD CONSTRAINT batch_specs_resolution_execution_format_check
    CHECK (resolution_execution_format IS NULL OR resolution_execution_format IN ('inline', 'execd'));

-- The format in which the job stores its output. It is selected when the job
-- is created, from its backend and the resolution format of its batch spec,
-- and does not change.
ALTER TABLE batch_spec_workspace_execution_jobs ADD COLUMN IF NOT EXISTS output_format TEXT NOT NULL DEFAULT 'inline';
ALTER TABLE batch_spec_workspace_execution_jobs DROP CONSTRAINT IF EXISTS batch_spec_workspace_execution_jobs_output_format_check;
ALTER TABLE batch_spec_workspace_execution_jobs ADD CONSTRAINT batch_spec_workspace_execution_jobs_output_format_check
    CHECK (output_format IN ('inline', 'execd'));

-- The worker queues read jobs through these views.
CREATE OR REPLACE VIEW batch_spec_workspace_execution_jobs_with_rank WITH (security_invoker = true) AS
 SELECT
    j.id,
    j.batch_spec_workspace_id,
    j.state,
    j.failure_message,
    j.started_at,
    j.finished_at,
    j.process_after,
    j.num_resets,
    j.num_failures,
    j.execution_logs,
    j.worker_hostname,
    j.last_heartbeat_at,
    j.created_at,
    j.updated_at,
    j.cancel,
    j.queued_at,
    j.user_id,
    j.version,
    q.place_in_global_queue,
    q.place_in_user_queue,
    j.tenant_id,
    j.changeset_hook_job_id,
    j.initiated_by,
    j.execution_backend,
    j.output_format
   FROM batch_spec_workspace_execution_jobs AS j
   LEFT JOIN batch_spec_workspace_execution_queue AS q ON j.id = q.id;

CREATE OR REPLACE VIEW batch_spec_workspace_execution_executor_jobs WITH (security_invoker = true) AS
SELECT * FROM batch_spec_workspace_execution_jobs_with_rank WHERE execution_backend = 'executor';

CREATE OR REPLACE VIEW batch_spec_workspace_execution_execd_jobs WITH (security_invoker = true) AS
SELECT * FROM batch_spec_workspace_execution_jobs_with_rank WHERE execution_backend = 'execd';
