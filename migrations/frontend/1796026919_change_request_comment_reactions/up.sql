-- Emoji reactions to change request comments, one row per user and emoji. A
-- comment's reactions are kept while it's deleted, so that they're shown again
-- if the code host restores it.
CREATE TABLE IF NOT EXISTS change_request_comment_reactions (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    comment_id BIGINT NOT NULL REFERENCES change_request_comments(id) ON DELETE CASCADE,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    emoji TEXT NOT NULL,
    CONSTRAINT change_request_comment_reactions_user UNIQUE (comment_id, user_id, emoji, tenant_id)
);

COMMENT ON COLUMN change_request_comment_reactions.emoji IS 'The emoji as a Unicode string, one of the reactions that Sourcegraph offers.';

-- Deleting a user deletes their reactions.
CREATE INDEX IF NOT EXISTS change_request_comment_reactions_user_id
    ON change_request_comment_reactions (user_id, tenant_id);

ALTER TABLE change_request_comment_reactions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON change_request_comment_reactions;
CREATE POLICY tenant_isolation_policy ON change_request_comment_reactions AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));
