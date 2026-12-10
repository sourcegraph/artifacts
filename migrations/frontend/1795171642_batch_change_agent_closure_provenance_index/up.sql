CREATE INDEX CONCURRENTLY IF NOT EXISTS batch_changes_closed_by_agent_cleanup_id_idx
    ON batch_changes (closed_by_agent_cleanup_id, tenant_id)
    WHERE closed_by_agent_cleanup_id IS NOT NULL;
