-- Replace the tenant_id-first index with the tenant_id-last one the preceding
-- migration built, keeping the original name. The rename only happens while
-- the new index still has its temporary name, so rerunning this migration does
-- not drop the replacement.
DO $$
BEGIN
    IF to_regclass('repository_fetch_history_telemetry_unexported_idx') IS NOT NULL THEN
        DROP INDEX IF EXISTS repository_fetch_history_telemetry_unexported;
        ALTER INDEX repository_fetch_history_telemetry_unexported_idx RENAME TO repository_fetch_history_telemetry_unexported;
    END IF;
END
$$;
