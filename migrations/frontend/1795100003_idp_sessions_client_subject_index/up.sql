-- Consent revocation invalidates codes after marking their sessions deleted,
-- so this index must also cover revoked sessions.
CREATE INDEX CONCURRENTLY IF NOT EXISTS idp_sessions_client_subject_idx
    ON idp_sessions (client_id, (claims->>'sub'), tenant_id);
