ALTER TABLE execd_sessions ADD COLUMN IF NOT EXISTS pool_wait_reason text;
ALTER TABLE execd_sessions ADD COLUMN IF NOT EXISTS pool_waited_at timestamp with time zone;

COMMENT ON COLUMN execd_sessions.pool_wait_reason IS 'Reason, such as POOL_FULL or POOL_DRAINING, with which the session manager last refused to admit the session to its pool. The session waits while it is creating and has no manager_session_id.';
COMMENT ON COLUMN execd_sessions.pool_waited_at IS 'Time when the session manager last refused to admit the session to its pool.';
