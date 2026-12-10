ALTER TABLE resource_permissions ADD COLUMN IF NOT EXISTS expires_at TIMESTAMP WITH TIME ZONE;

-- A user can hold more than one action on a resource, such as a READ grant that
-- does not expire and a WRITE grant that does.
ALTER TABLE resource_permissions DROP CONSTRAINT IF EXISTS resource_permissions_unique_grant;
ALTER TABLE resource_permissions ADD CONSTRAINT resource_permissions_unique_grant
    UNIQUE (tenant_id, resource_type, resource_id, user_id, action);
