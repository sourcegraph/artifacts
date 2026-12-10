-- resource_permissions grants a user an action on one resource, such as WRITE
-- on one batch change. resource_type and action are validated against
-- internal/rbac/schema.yaml. resource_id has no foreign key because it points
-- at different tables per resource type.
CREATE TABLE IF NOT EXISTS resource_permissions (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    resource_type TEXT NOT NULL CONSTRAINT resource_type_not_blank CHECK (resource_type <> ''),
    resource_id BIGINT NOT NULL,
    action TEXT NOT NULL CONSTRAINT action_not_blank CHECK (action <> ''),
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE DEFERRABLE,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT resource_permissions_unique_grant UNIQUE (tenant_id, resource_type, resource_id, user_id)
);

CREATE INDEX IF NOT EXISTS resource_permissions_user_id_idx
    ON resource_permissions (tenant_id, user_id, resource_type, resource_id);

ALTER TABLE resource_permissions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON resource_permissions;
CREATE POLICY tenant_isolation_policy ON resource_permissions AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));
