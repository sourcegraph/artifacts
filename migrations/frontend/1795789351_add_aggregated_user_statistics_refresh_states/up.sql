-- aggregated_user_statistics_refresh_states records, per tenant, when the
-- worker last started refreshing aggregated_user_statistics. A refresh reads
-- all of event_logs, so the worker uses this to start at most one refresh per
-- interval, across worker restarts and replicas.
CREATE TABLE IF NOT EXISTS aggregated_user_statistics_refresh_states (
    id              BIGSERIAL PRIMARY KEY,
    tenant_id       INTEGER NOT NULL DEFAULT (current_setting('app.current_tenant'::text))::integer,
    last_started_at TIMESTAMP WITH TIME ZONE NOT NULL,
    CONSTRAINT aggregated_user_statistics_refresh_states_tenant_key UNIQUE (tenant_id)
);

ALTER TABLE aggregated_user_statistics_refresh_states ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS tenant_isolation_policy ON aggregated_user_statistics_refresh_states;
CREATE POLICY tenant_isolation_policy ON aggregated_user_statistics_refresh_states AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT (current_setting('app.current_tenant'::text))::integer AS current_tenant));
