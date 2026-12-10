-- Replace the tenant_id-first indexes with the tenant_id-last ones the
-- preceding migrations built, keeping the original names. The rename only
-- happens while the new index still has its temporary name, so rerunning this
-- migration does not drop the replacement.
DO $$
BEGIN
    IF to_regclass('repository_fetch_history_started_at_idx') IS NOT NULL THEN
        DROP INDEX IF EXISTS repository_fetch_history_started_at;
        ALTER INDEX repository_fetch_history_started_at_idx RENAME TO repository_fetch_history_started_at;
    END IF;
    IF to_regclass('repository_fetch_history_repository_started_at_idx') IS NOT NULL THEN
        DROP INDEX IF EXISTS repository_fetch_history_repository_id;
        ALTER INDEX repository_fetch_history_repository_started_at_idx RENAME TO repository_fetch_history_repository_id;
    END IF;
END
$$;
