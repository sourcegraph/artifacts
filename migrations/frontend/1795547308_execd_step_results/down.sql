ALTER TABLE batch_spec_workspaces DROP COLUMN IF EXISTS execd_cached_step_key;
ALTER TABLE batch_spec_workspaces DROP COLUMN IF EXISTS execd_cached_step_index;

DROP TABLE IF EXISTS batch_changes_execd_step_cache_entries;

DROP TABLE IF EXISTS batch_spec_workspace_execution_job_steps;

ALTER TABLE batch_spec_workspace_execution_jobs DROP COLUMN IF EXISTS output_attempt;
