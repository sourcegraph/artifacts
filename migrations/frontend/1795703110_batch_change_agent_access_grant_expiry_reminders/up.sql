-- The expires_at value whose 1-hour reminder was sent. Extending a grant changes expires_at, so the new expiry gets its own reminder.
ALTER TABLE batch_change_agent_access_grants ADD COLUMN IF NOT EXISTS expiry_reminded_for TIMESTAMP WITH TIME ZONE;

CREATE INDEX IF NOT EXISTS batch_change_agent_access_grants_expiring_idx
    ON batch_change_agent_access_grants (tenant_id, expires_at)
    WHERE relation = 'collaborator' AND revoked_at IS NULL AND expires_at IS NOT NULL;
