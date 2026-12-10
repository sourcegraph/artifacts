-- Single-tenant instances connect as the table owner, so row-level security
-- adds no tenant_id predicate. Put tenant_id last so the telemetry export can
-- read unexported results in ID order without it, instead of scanning the
-- primary key past every exported result.
CREATE INDEX CONCURRENTLY IF NOT EXISTS repository_fetch_history_telemetry_unexported_idx
    ON repository_fetch_history (id, tenant_id)
    WHERE telemetry_exported_at IS NULL;
