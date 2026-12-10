-- The Sourcegraph user who wrote the comment, if any. Deleting the user keeps
-- the comment, which then shows its code-host author.
ALTER TABLE change_request_comments
    ADD COLUMN IF NOT EXISTS author_user_id INTEGER REFERENCES users (id) ON DELETE SET NULL;

-- Deleting a user sets their comments' author to NULL.
CREATE INDEX IF NOT EXISTS change_request_comments_author_user
    ON change_request_comments (author_user_id, tenant_id) WHERE author_user_id IS NOT NULL;
