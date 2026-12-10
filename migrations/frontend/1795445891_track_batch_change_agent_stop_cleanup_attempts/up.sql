ALTER TABLE batch_change_agents
    ADD COLUMN IF NOT EXISTS stop_cleanup_requested_at TIMESTAMP WITH TIME ZONE;

COMMENT ON COLUMN batch_change_agents.stop_cleanup_requested_at IS
    'Most recent stop cleanup attempt, refreshed on every stop request including retries.';
