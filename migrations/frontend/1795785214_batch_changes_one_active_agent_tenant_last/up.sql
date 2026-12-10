-- Single-tenant instances connect as the table owner, so row-level security
-- adds no tenant_id predicate to lookups by agent_id. Put tenant_id last so
-- they need not walk the whole index. A later migration swaps this in under
-- the original name.
CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS batch_changes_one_active_agent_tenant_last
    ON batch_changes (agent_id, tenant_id)
    WHERE agent_id IS NOT NULL;
