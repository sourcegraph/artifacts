ALTER TABLE batch_change_agents
    ADD COLUMN IF NOT EXISTS creator_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL DEFERRABLE,
    ADD COLUMN IF NOT EXISTS handed_over_at TIMESTAMP WITH TIME ZONE;

COMMENT ON COLUMN batch_change_agents.creator_user_id IS 'User who created the agent. Ownership transfers do not change it.';
COMMENT ON COLUMN batch_change_agents.handed_over_at IS 'When the agent was first handed over to another owner.';

UPDATE batch_change_agents AS a
SET creator_user_id = g.user_id
FROM (
    SELECT DISTINCT ON (agent_id) agent_id, user_id
    FROM batch_change_agent_access_grants
    WHERE relation = 'owner'
    ORDER BY agent_id, created_at, id
) AS g
WHERE
    g.agent_id = a.id
    AND a.creator_user_id IS NULL;

UPDATE batch_change_agents AS a
SET handed_over_at = g.handed_over_at
FROM (
    SELECT agent_id, MIN(created_at) AS handed_over_at
    FROM batch_change_agent_access_grants
    WHERE provenance = 'handover'
    GROUP BY agent_id
) AS g
WHERE
    g.agent_id = a.id
    AND a.handed_over_at IS NULL;

INSERT INTO resource_permissions (tenant_id, resource_type, resource_id, user_id, action, created_at)
SELECT tenant_id, 'BATCH_CHANGE_AGENT', id, owner_user_id, 'MANAGE', created_at
FROM batch_change_agents
ON CONFLICT DO NOTHING;

INSERT INTO resource_permissions (tenant_id, resource_type, resource_id, user_id, action, created_at, expires_at)
SELECT
    g.tenant_id, 'BATCH_CHANGE_AGENT', g.agent_id, g.user_id,
    CASE g.relation WHEN 'viewer' THEN 'READ' ELSE 'WRITE' END,
    g.created_at, g.expires_at
FROM batch_change_agent_access_grants AS g
JOIN batch_change_agents AS a ON a.id = g.agent_id
WHERE
    g.relation IN ('viewer', 'collaborator')
    AND g.user_id IS NOT NULL
    AND g.user_id <> a.owner_user_id
    AND g.revoked_at IS NULL
    AND (g.expires_at IS NULL OR g.expires_at > NOW())
ORDER BY g.id
ON CONFLICT DO NOTHING;

-- Former collaborators keep an expired grant, so they learn that their access ended.
INSERT INTO resource_permissions (tenant_id, resource_type, resource_id, user_id, action, created_at, expires_at)
SELECT DISTINCT ON (g.tenant_id, g.agent_id, g.user_id)
    g.tenant_id, 'BATCH_CHANGE_AGENT', g.agent_id, g.user_id, 'WRITE',
    g.created_at, LEAST(COALESCE(g.revoked_at, g.expires_at), NOW())
FROM batch_change_agent_access_grants AS g
JOIN batch_change_agents AS a ON a.id = g.agent_id
WHERE
    g.relation = 'collaborator'
    AND g.user_id IS NOT NULL
    AND (g.revoked_at IS NOT NULL OR g.expires_at <= NOW())
ORDER BY g.tenant_id, g.agent_id, g.user_id, g.id DESC
ON CONFLICT DO NOTHING;

-- The expires_at value whose 1-hour reminder was sent, per collaborator grant.
CREATE TABLE IF NOT EXISTS batch_change_agent_grant_expiry_reminders (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    grant_id BIGINT NOT NULL REFERENCES resource_permissions(id) ON DELETE CASCADE DEFERRABLE,
    reminded_for TIMESTAMP WITH TIME ZONE,
    CONSTRAINT batch_change_agent_grant_expiry_reminders_pkey PRIMARY KEY (tenant_id, grant_id)
);

ALTER TABLE batch_change_agent_grant_expiry_reminders ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON batch_change_agent_grant_expiry_reminders;
CREATE POLICY tenant_isolation_policy ON batch_change_agent_grant_expiry_reminders AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

INSERT INTO batch_change_agent_grant_expiry_reminders (tenant_id, grant_id, reminded_for)
SELECT rp.tenant_id, rp.id, g.expiry_reminded_for
FROM batch_change_agent_access_grants AS g
JOIN resource_permissions AS rp ON
    rp.tenant_id = g.tenant_id
    AND rp.resource_type = 'BATCH_CHANGE_AGENT'
    AND rp.resource_id = g.agent_id
    AND rp.user_id = g.user_id
    AND rp.action = 'WRITE'
WHERE
    g.relation = 'collaborator'
    AND g.revoked_at IS NULL
    AND g.expiry_reminded_for IS NOT NULL
ON CONFLICT DO NOTHING;

-- Until the old table is dropped, copy writes of code that still uses it.
-- Newer code writes both tables and turns this off for its own writes.
CREATE OR REPLACE FUNCTION func_batch_change_agent_access_grants_sync() RETURNS trigger AS $$
DECLARE
    grant_action text := CASE NEW.relation WHEN 'owner' THEN 'MANAGE' WHEN 'viewer' THEN 'READ' ELSE 'WRITE' END;
    new_grant_id bigint;
BEGIN
    IF NEW.user_id IS NULL OR current_setting('batch_change_agents.legacy_grant_sync', true) = 'off' THEN
        RETURN NULL;
    END IF;

    IF NEW.revoked_at IS NOT NULL THEN
        IF TG_OP = 'INSERT' OR OLD.revoked_at IS NOT NULL THEN
            RETURN NULL;
        END IF;
        -- A revoked collaborator grant expires, so the user stays a former collaborator.
        -- Ownership supersedes any grant of the new owner.
        IF NEW.relation = 'collaborator' AND NEW.user_id <> (SELECT owner_user_id FROM batch_change_agents WHERE id = NEW.agent_id) THEN
            UPDATE resource_permissions
            SET expires_at = LEAST(COALESCE(expires_at, NEW.revoked_at), NEW.revoked_at)
            WHERE tenant_id = NEW.tenant_id AND resource_type = 'BATCH_CHANGE_AGENT' AND resource_id = NEW.agent_id
                AND user_id = NEW.user_id AND action = grant_action;
        ELSE
            DELETE FROM resource_permissions
            WHERE tenant_id = NEW.tenant_id AND resource_type = 'BATCH_CHANGE_AGENT' AND resource_id = NEW.agent_id
                AND user_id = NEW.user_id AND action = grant_action;
        END IF;
        RETURN NULL;
    END IF;

    -- A new invitation is a new grant, not an extension of an expired one.
    IF TG_OP = 'INSERT' AND NEW.relation = 'collaborator' THEN
        DELETE FROM resource_permissions
        WHERE tenant_id = NEW.tenant_id AND resource_type = 'BATCH_CHANGE_AGENT' AND resource_id = NEW.agent_id
            AND user_id = NEW.user_id AND action = grant_action AND expires_at <= NOW();
    END IF;

    INSERT INTO resource_permissions (tenant_id, resource_type, resource_id, user_id, action, created_at, expires_at)
    VALUES (NEW.tenant_id, 'BATCH_CHANGE_AGENT', NEW.agent_id, NEW.user_id, grant_action, NEW.created_at, NEW.expires_at)
    ON CONFLICT (tenant_id, resource_type, resource_id, user_id, action) DO UPDATE SET expires_at = EXCLUDED.expires_at
    RETURNING id INTO new_grant_id;

    IF NEW.relation = 'collaborator' THEN
        INSERT INTO batch_change_agent_grant_expiry_reminders (tenant_id, grant_id, reminded_for)
        VALUES (NEW.tenant_id, new_grant_id, NEW.expiry_reminded_for)
        ON CONFLICT (tenant_id, grant_id) DO UPDATE SET reminded_for = EXCLUDED.reminded_for;
    ELSIF NEW.provenance = 'creation' THEN
        UPDATE batch_change_agents SET creator_user_id = COALESCE(creator_user_id, NEW.user_id) WHERE id = NEW.agent_id;
    ELSIF NEW.relation = 'owner' THEN
        UPDATE batch_change_agents SET handed_over_at = COALESCE(handed_over_at, NEW.created_at) WHERE id = NEW.agent_id;
    END IF;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trigger_batch_change_agent_access_grants_sync ON batch_change_agent_access_grants;
-- Older code only updates these columns. Foreign key actions on other columns do not fire it.
CREATE TRIGGER trigger_batch_change_agent_access_grants_sync AFTER INSERT OR UPDATE OF revoked_at, expires_at, expiry_reminded_for ON batch_change_agent_access_grants
    FOR EACH ROW EXECUTE FUNCTION func_batch_change_agent_access_grants_sync();
