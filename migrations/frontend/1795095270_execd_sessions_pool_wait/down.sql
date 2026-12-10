ALTER TABLE execd_sessions DROP COLUMN IF EXISTS pool_waited_at;
ALTER TABLE execd_sessions DROP COLUMN IF EXISTS pool_wait_reason;
