CREATE INDEX CONCURRENTLY IF NOT EXISTS idp_id_tokens_active_session_idx
    ON idp_id_tokens (session_id, tenant_id)
    WHERE deleted_at IS NULL;
