-- Give the tenant_id-last indexes back the temporary names the preceding
-- migrations created them with, and restore the tenant_id-first indexes.
DO $$
BEGIN
    IF to_regclass('repository_fetch_history_started_at_idx') IS NULL THEN
        ALTER INDEX IF EXISTS repository_fetch_history_started_at RENAME TO repository_fetch_history_started_at_idx;
    END IF;
    IF to_regclass('repository_fetch_history_repository_started_at_idx') IS NULL THEN
        ALTER INDEX IF EXISTS repository_fetch_history_repository_id RENAME TO repository_fetch_history_repository_started_at_idx;
    END IF;
END
$$;
CREATE INDEX IF NOT EXISTS repository_fetch_history_started_at
    ON repository_fetch_history (tenant_id, started_at DESC, id DESC);
CREATE INDEX IF NOT EXISTS repository_fetch_history_repository_id
    ON repository_fetch_history (tenant_id, repository_id, started_at DESC, id DESC);
