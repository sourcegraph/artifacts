-- Single-tenant instances connect as the table owner, so row-level security
-- adds no tenant_id predicate. Put tenant_id last so the repository update log
-- can read the newest history rows without it.
CREATE INDEX CONCURRENTLY IF NOT EXISTS repository_fetch_history_started_at_idx
    ON repository_fetch_history (started_at DESC, id DESC, tenant_id);
