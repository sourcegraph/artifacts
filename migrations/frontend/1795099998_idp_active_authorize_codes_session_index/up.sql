CREATE INDEX CONCURRENTLY IF NOT EXISTS idp_authorize_codes_active_session_idx
    ON idp_authorize_codes (session_id, tenant_id)
    WHERE active = true;
