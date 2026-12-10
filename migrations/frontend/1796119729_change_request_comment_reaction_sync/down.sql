ALTER TABLE change_requests DROP COLUMN IF EXISTS github_installation_id;
ALTER TABLE change_requests DROP COLUMN IF EXISTS github_app_id;

DROP INDEX IF EXISTS change_request_comment_reactions_account;

-- Code-host accounts' reactions have no user to keep, and the next
-- synchronization after upgrading again fetches them; removed reactions are
-- gone. A repeated run finds the columns already dropped.
DO $$
BEGIN
    IF EXISTS (
        SELECT FROM information_schema.columns
        WHERE table_name = 'change_request_comment_reactions' AND column_name = 'deleted_at'
    ) THEN
        DELETE FROM change_request_comment_reactions WHERE user_id IS NULL OR deleted_at IS NOT NULL;
    END IF;
END
$$;

ALTER TABLE change_request_comment_reactions DROP CONSTRAINT IF EXISTS change_request_comment_reactions_reactor_check;
ALTER TABLE change_request_comment_reactions DROP CONSTRAINT IF EXISTS change_request_comment_reactions_sync_state_check;
ALTER TABLE change_request_comment_reactions DROP COLUMN IF EXISTS deleted_at;
ALTER TABLE change_request_comment_reactions DROP COLUMN IF EXISTS sync_state;
ALTER TABLE change_request_comment_reactions DROP COLUMN IF EXISTS author_account_id;
ALTER TABLE change_request_comment_reactions DROP COLUMN IF EXISTS author_login;
ALTER TABLE change_request_comment_reactions ALTER COLUMN user_id SET NOT NULL;

COMMENT ON COLUMN change_request_comment_reactions.user_id IS NULL;
