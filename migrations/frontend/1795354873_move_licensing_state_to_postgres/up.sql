-- license_max_user_counts records, per license, the highest number of user
-- accounts seen while that license was in use. It is reported as the actual
-- user count for licensing and true-ups, so it must never go down.
CREATE TABLE IF NOT EXISTS license_max_user_counts (
    id                BIGSERIAL PRIMARY KEY,
    tenant_id         INTEGER NOT NULL DEFAULT (current_setting('app.current_tenant'::text))::integer,
    -- Signature of the license key, or 'no_license' when none is configured.
    license_signature TEXT NOT NULL,
    max_user_count    INTEGER NOT NULL,
    -- When max_user_count was first reached.
    reached_at        TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT license_max_user_counts_signature_tenant_key UNIQUE (license_signature, tenant_id)
);

ALTER TABLE license_max_user_counts ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS tenant_isolation_policy ON license_max_user_counts;
CREATE POLICY tenant_isolation_policy ON license_max_user_counts AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT (current_setting('app.current_tenant'::text))::integer AS current_tenant));

-- license_online_check_states holds the latest result of checking the
-- configured license key with Enterprise Portal, one row per tenant.
CREATE TABLE IF NOT EXISTS license_online_check_states (
    id              BIGSERIAL PRIMARY KEY,
    tenant_id       INTEGER NOT NULL DEFAULT (current_setting('app.current_tenant'::text))::integer,
    -- SHA-256 of the license key that was checked, hex encoded.
    license_hash    TEXT NOT NULL,
    is_valid        BOOLEAN NOT NULL,
    -- Why the license is invalid, if Enterprise Portal gave a reason.
    invalid_reason  TEXT,
    last_checked_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT license_online_check_states_tenant_key UNIQUE (tenant_id)
);

ALTER TABLE license_online_check_states ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS tenant_isolation_policy ON license_online_check_states;
CREATE POLICY tenant_isolation_policy ON license_online_check_states AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT (current_setting('app.current_tenant'::text))::integer AS current_tenant));
