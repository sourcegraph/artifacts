CREATE INDEX CONCURRENTLY IF NOT EXISTS idp_tokens_active_session_idx
    ON idp_tokens (session_id, tenant_id)
    WHERE active = true;
