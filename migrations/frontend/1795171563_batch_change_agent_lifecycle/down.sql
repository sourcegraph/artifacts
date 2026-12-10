ALTER TABLE batch_changes DROP COLUMN IF EXISTS closed_by_agent_cleanup_id;
DROP TABLE IF EXISTS batch_change_agent_cleanup_jobs;
ALTER TABLE batch_change_agents
    DROP COLUMN IF EXISTS lifecycle_state,
    DROP COLUMN IF EXISTS lifecycle_changed_at,
    DROP COLUMN IF EXISTS lifecycle_changed_by_user_id,
    DROP COLUMN IF EXISTS lifecycle_revision;
