DELETE FROM resource_permissions AS a
USING resource_permissions AS b
WHERE
    a.tenant_id = b.tenant_id
    AND a.resource_type = b.resource_type
    AND a.resource_id = b.resource_id
    AND a.user_id = b.user_id
    AND a.id < b.id;

ALTER TABLE resource_permissions DROP CONSTRAINT IF EXISTS resource_permissions_unique_grant;
ALTER TABLE resource_permissions ADD CONSTRAINT resource_permissions_unique_grant
    UNIQUE (tenant_id, resource_type, resource_id, user_id);

ALTER TABLE resource_permissions DROP COLUMN IF EXISTS expires_at;
