CREATE INDEX CONCURRENTLY IF NOT EXISTS repository_fetch_history_repository_started_at_idx
    ON repository_fetch_history (repository_id, started_at DESC, id DESC, tenant_id);
