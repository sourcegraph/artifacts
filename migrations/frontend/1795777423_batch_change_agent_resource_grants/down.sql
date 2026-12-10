DROP TRIGGER IF EXISTS trigger_batch_change_agent_access_grants_sync ON batch_change_agent_access_grants;
DROP FUNCTION IF EXISTS func_batch_change_agent_access_grants_sync();

DROP TABLE IF EXISTS batch_change_agent_grant_expiry_reminders;

DELETE FROM resource_permissions WHERE resource_type = 'BATCH_CHANGE_AGENT';

ALTER TABLE batch_change_agents
    DROP COLUMN IF EXISTS creator_user_id,
    DROP COLUMN IF EXISTS handed_over_at;
