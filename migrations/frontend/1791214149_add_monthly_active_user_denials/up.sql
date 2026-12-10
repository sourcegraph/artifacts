-- monthly_active_user_denials records which user accounts were denied a seat by
-- the monthly active user gate in a given calendar month (UTC), so that site
-- admins can see who wanted to use Sourcegraph without a seat and buy more.
--
-- One row per user and month, written by the first denial; later denials in
-- the same month leave it unchanged. Rows are kept once a user gets a seat;
-- readers compare against monthly_active_users to find users still waiting.
--
-- user_id intentionally has no foreign key to users(id), matching
-- monthly_active_users.
CREATE TABLE IF NOT EXISTS monthly_active_user_denials (
    id              BIGSERIAL PRIMARY KEY,
    tenant_id       INTEGER NOT NULL DEFAULT (current_setting('app.current_tenant'::text))::integer,
    user_id         INTEGER NOT NULL,
    -- First day of the UTC calendar month this row covers.
    month           DATE NOT NULL,
    first_denied_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT monthly_active_user_denials_tenant_month_user_key UNIQUE (tenant_id, month, user_id)
);

ALTER TABLE monthly_active_user_denials ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS tenant_isolation_policy ON monthly_active_user_denials;
CREATE POLICY tenant_isolation_policy ON monthly_active_user_denials AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT (current_setting('app.current_tenant'::text))::integer AS current_tenant));
