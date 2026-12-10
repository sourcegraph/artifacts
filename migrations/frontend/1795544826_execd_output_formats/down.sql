DROP VIEW IF EXISTS batch_spec_workspace_execution_execd_jobs;
DROP VIEW IF EXISTS batch_spec_workspace_execution_executor_jobs;
DROP VIEW IF EXISTS batch_spec_workspace_execution_jobs_with_rank;

ALTER TABLE batch_spec_workspace_execution_jobs DROP COLUMN IF EXISTS output_format;
ALTER TABLE batch_specs DROP COLUMN IF EXISTS resolution_execution_format;

CREATE VIEW batch_spec_workspace_execution_jobs_with_rank WITH (security_invoker = true) AS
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
    j.execution_backend
   FROM batch_spec_workspace_execution_jobs AS j
   LEFT JOIN batch_spec_workspace_execution_queue AS q ON j.id = q.id;

CREATE VIEW batch_spec_workspace_execution_executor_jobs WITH (security_invoker = true) AS
SELECT * FROM batch_spec_workspace_execution_jobs_with_rank WHERE execution_backend = 'executor';

CREATE VIEW batch_spec_workspace_execution_execd_jobs WITH (security_invoker = true) AS
SELECT * FROM batch_spec_workspace_execution_jobs_with_rank WHERE execution_backend = 'execd';
