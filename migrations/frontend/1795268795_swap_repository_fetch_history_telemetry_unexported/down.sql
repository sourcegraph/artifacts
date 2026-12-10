-- Give the tenant_id-last index back the temporary name the preceding
-- migration created it with, and restore the tenant_id-first index.
DO $$
BEGIN
    IF to_regclass('repository_fetch_history_telemetry_unexported_idx') IS NULL THEN
        ALTER INDEX IF EXISTS repository_fetch_history_telemetry_unexported RENAME TO repository_fetch_history_telemetry_unexported_idx;
    END IF;
END
$$;
CREATE INDEX IF NOT EXISTS repository_fetch_history_telemetry_unexported
    ON repository_fetch_history (tenant_id, id)
    WHERE telemetry_exported_at IS NULL;
