-- Single-tenant instances connect as the table owner, and the changesets RLS
-- policy is an OR that is never an index condition, so lookups by
-- owned_by_batch_change_id carry no tenant_id predicate. With tenant_id first
-- they walk the whole index. A later migration swaps this in under the
-- original name.
CREATE INDEX CONCURRENTLY IF NOT EXISTS changesets_owned_by_batch_change_id_tenant_last
    ON changesets (owned_by_batch_change_id, tenant_id)
    WHERE owned_by_batch_change_id IS NOT NULL;
