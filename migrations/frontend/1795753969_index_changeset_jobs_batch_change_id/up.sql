-- Agent notification and status queries look up a batch change's changeset jobs
-- by batch_change_id. Without this index each lookup scans the whole table.
-- tenant_id goes last: single-tenant instances connect as the table owner, so
-- row-level security adds no tenant_id predicate.
CREATE INDEX CONCURRENTLY IF NOT EXISTS changeset_jobs_batch_change_id_idx
    ON changeset_jobs (batch_change_id, tenant_id);
