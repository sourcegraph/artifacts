DROP VIEW IF EXISTS changeset_hook_event_executor_jobs;
DROP VIEW IF EXISTS changeset_hook_event_execd_jobs;
DROP TABLE IF EXISTS changeset_hook_event_job_steps;
ALTER TABLE changeset_hook_event_jobs
    DROP COLUMN IF EXISTS execution_backend,
    DROP COLUMN IF EXISTS output_format,
    DROP COLUMN IF EXISTS output_attempt;
