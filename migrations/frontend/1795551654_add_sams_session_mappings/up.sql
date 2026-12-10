CREATE TABLE IF NOT EXISTS sams_session_mappings (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    sams_session_id TEXT NOT NULL,
    session_id TEXT NOT NULL,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    expires_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT sams_session_mappings_sams_session_id_unique UNIQUE (sams_session_id, tenant_id)
);

COMMENT ON TABLE sams_session_mappings IS 'Maps a SAMS session to the Sourcegraph session created when the user signed in with it, so that signing out of or revoking the SAMS session also ends the Sourcegraph session.';
COMMENT ON COLUMN sams_session_mappings.sams_session_id IS 'SAMS session ID, the value of the accounts_session_v2 cookie.';
COMMENT ON COLUMN sams_session_mappings.session_id IS 'Sourcegraph session ID, the decoded value of the sgs cookie.';
COMMENT ON COLUMN sams_session_mappings.expires_at IS 'When the Sourcegraph session expires at the latest. Expired rows are deleted periodically.';

CREATE INDEX IF NOT EXISTS sams_session_mappings_expires_at ON sams_session_mappings (expires_at, tenant_id);

ALTER TABLE sams_session_mappings ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON sams_session_mappings;
CREATE POLICY tenant_isolation_policy ON sams_session_mappings AS PERMISSIVE FOR ALL TO PUBLIC USING (tenant_id = ( SELECT (current_setting('app.current_tenant'::text))::integer AS current_tenant));
