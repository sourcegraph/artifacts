ALTER TABLE batch_changes ADD COLUMN IF NOT EXISTS last_agent_publish_bulk_group text;

COMMENT ON COLUMN batch_changes.last_agent_publish_bulk_group IS '`changeset_jobs.bulk_group` of the last agent publish that created jobs; NULL if none since the column was added.';
