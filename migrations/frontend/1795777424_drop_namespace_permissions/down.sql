-- Recreates the table empty. Rows dropped by up.sql are not restored.
CREATE TABLE IF NOT EXISTS namespace_permissions (
    id SERIAL PRIMARY KEY,
    namespace TEXT NOT NULL CONSTRAINT namespace_not_blank CHECK (namespace <> ''),
    resource_id INTEGER NOT NULL,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE DEFERRABLE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer
);

CREATE UNIQUE INDEX IF NOT EXISTS unique_resource_permission ON namespace_permissions (namespace, resource_id, user_id);

ALTER TABLE namespace_permissions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON namespace_permissions;
CREATE POLICY tenant_isolation_policy ON namespace_permissions AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));
