-- Agent notification and status queries look up a batch change's batch specs
-- by batch_change_id. Without this index each lookup scans the whole table.
-- tenant_id goes last: single-tenant instances connect as the table owner, so
-- row-level security adds no tenant_id predicate.
CREATE INDEX CONCURRENTLY IF NOT EXISTS batch_specs_batch_change_id_idx
    ON batch_specs (batch_change_id, tenant_id)
    WHERE batch_change_id IS NOT NULL;
