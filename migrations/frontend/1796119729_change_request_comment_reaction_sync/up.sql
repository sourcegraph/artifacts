-- Reactions with an emoji the code host supports sync with the code host. A
-- reaction is either a Sourcegraph user's, which the code host doesn't have
-- yet or refused, or a code-host account's, as the code host has it; reads
-- resolve the account to the user who linked it. sync_state is local for a
-- user's reaction that stays in Sourcegraph, pending until the code host has a
-- reaction added or removed in Sourcegraph, and synced for an account's
-- reaction that the code host has. A removed reaction keeps its row, with
-- deleted_at set, until the code host removed it too.
ALTER TABLE change_request_comment_reactions ALTER COLUMN user_id DROP NOT NULL;
ALTER TABLE change_request_comment_reactions ADD COLUMN IF NOT EXISTS author_login TEXT;
ALTER TABLE change_request_comment_reactions ADD COLUMN IF NOT EXISTS author_account_id TEXT;
ALTER TABLE change_request_comment_reactions ADD COLUMN IF NOT EXISTS sync_state TEXT NOT NULL DEFAULT 'local';
ALTER TABLE change_request_comment_reactions ADD COLUMN IF NOT EXISTS deleted_at TIMESTAMP WITH TIME ZONE;

ALTER TABLE change_request_comment_reactions DROP CONSTRAINT IF EXISTS change_request_comment_reactions_sync_state_check;
ALTER TABLE change_request_comment_reactions ADD CONSTRAINT change_request_comment_reactions_sync_state_check
    CHECK (sync_state IN ('local', 'pending', 'synced'));
ALTER TABLE change_request_comment_reactions DROP CONSTRAINT IF EXISTS change_request_comment_reactions_reactor_check;
ALTER TABLE change_request_comment_reactions ADD CONSTRAINT change_request_comment_reactions_reactor_check
    CHECK ((user_id IS NULL) <> (author_account_id IS NULL));

COMMENT ON COLUMN change_request_comment_reactions.user_id IS 'The Sourcegraph user who reacted, for a reaction that the code host does not have yet or refused, or NULL for a code-host account''s reaction.';
COMMENT ON COLUMN change_request_comment_reactions.author_account_id IS 'The code-host account that reacted, for a reaction that the code host has.';

-- A code-host account reacts with an emoji once.
CREATE UNIQUE INDEX IF NOT EXISTS change_request_comment_reactions_account
    ON change_request_comment_reactions (comment_id, author_account_id, emoji, tenant_id)
    WHERE author_account_id IS NOT NULL;

-- The GitHub App installation that last synchronized a change request, so that
-- looking at it can queue another synchronization.
ALTER TABLE change_requests ADD COLUMN IF NOT EXISTS github_app_id INTEGER;
ALTER TABLE change_requests ADD COLUMN IF NOT EXISTS github_installation_id BIGINT;
