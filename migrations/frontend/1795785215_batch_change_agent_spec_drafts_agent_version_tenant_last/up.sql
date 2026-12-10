-- Single-tenant instances connect as the table owner, so row-level security
-- adds no tenant_id predicate to lookups by agent_id. Put tenant_id last so
-- they need not scan every draft. A later migration swaps this in under the
-- original name.
CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS batch_change_agent_spec_drafts_agent_version_tenant_last
    ON batch_change_agent_spec_drafts (agent_id, version, tenant_id);
