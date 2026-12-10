DROP TABLE IF EXISTS change_request_comment_push_jobs;

ALTER TABLE change_request_comment_threads DROP COLUMN IF EXISTS head_sha;

ALTER TABLE change_request_comments DROP COLUMN IF EXISTS sync_error;
-- Comments that were never pushed can't be represented anymore.
DELETE FROM change_request_comments WHERE sync_state <> 'synced' AND remote_node_id IS NULL;
UPDATE change_request_comments SET sync_state = 'synced' WHERE sync_state <> 'synced';
ALTER TABLE change_request_comments DROP CONSTRAINT IF EXISTS change_request_comments_sync_state_check;
ALTER TABLE change_request_comments ADD CONSTRAINT change_request_comments_sync_state_check
    CHECK (sync_state IN ('synced'));
