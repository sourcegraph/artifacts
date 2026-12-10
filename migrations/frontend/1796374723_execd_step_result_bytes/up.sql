ALTER TABLE batch_spec_workspace_execution_job_steps ADD COLUMN IF NOT EXISTS result_bytes BIGINT;

COMMENT ON COLUMN batch_spec_workspace_execution_job_steps.result_bytes IS 'Size of the redacted result object. NULL when it was not uploaded or its size is unknown.';

-- Backfill the result size of steps recorded before this column existed from
-- the cache entry that names the step's result object. A newer run can point
-- the same cache key at another object, so match the object key, not the
-- cache key. Steps whose cache entry was evicted keep an unknown size.
UPDATE batch_spec_workspace_execution_job_steps s
SET result_bytes = e.result_bytes
FROM batch_changes_execd_step_cache_entries e
WHERE s.cache_key IS NOT NULL
    AND s.result_bytes IS NULL
    AND e.tenant_id = s.tenant_id
    AND e.result_object_key = s.object_prefix || 'result';
