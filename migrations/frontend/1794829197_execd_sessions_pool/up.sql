ALTER TABLE execd_sessions ADD COLUMN IF NOT EXISTS pool text NOT NULL DEFAULT 'default';

COMMENT ON COLUMN execd_sessions.pool IS 'Session manager pool that the session counts toward, such as codeintel.';
