-- When the current occurrence of a notification began: when it was created,
-- when an upsert revived it after a dismissal, or when an upsert reported a
-- new event for it. Lists order by it, so a notification that recurs moves to
-- the top.
ALTER TABLE notifications ADD COLUMN IF NOT EXISTS last_occurred_at TIMESTAMP WITH TIME ZONE;

-- Set the default before the backfill, so rows that the previous version
-- inserts during the backfill, which don't name the column, get a value.
ALTER TABLE notifications ALTER COLUMN last_occurred_at SET DEFAULT NOW();

-- Release the exclusive lock of ADD COLUMN before rewriting rows.
COMMIT AND CHAIN;

-- created_at is when the first occurrence began. updated_at is not an
-- occurrence: refreshing an active notification and dismissing one also set it.
UPDATE notifications SET last_occurred_at = created_at WHERE last_occurred_at IS NULL;

ALTER TABLE notifications ALTER COLUMN last_occurred_at SET NOT NULL;

COMMENT ON COLUMN notifications.last_occurred_at IS 'When the current occurrence began: on insert, or when an upsert revived the dismissed notification or reported a new event.';
