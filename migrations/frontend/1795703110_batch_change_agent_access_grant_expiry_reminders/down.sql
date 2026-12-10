DROP INDEX IF EXISTS batch_change_agent_access_grants_expiring_idx;

ALTER TABLE batch_change_agent_access_grants DROP COLUMN IF EXISTS expiry_reminded_for;
