-- Discussions of change requests with Sourcegraph's own identities. Unlike
-- change_request_review_threads, which each synchronization replaces, rows are
-- merged with the code host's comments and keep their IDs across
-- synchronizations. While both exist, synchronization writes both, and reads
-- still use change_request_review_threads.
--
-- A thread is a conversation and where it's attached: a line or file thread,
-- or a PR-level comment or review summary with its replies. Change requests
-- can't be deleted while they have comments, which will hold data that the
-- code host doesn't have.
CREATE TABLE IF NOT EXISTS change_request_comment_threads (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    change_request_id BIGINT NOT NULL REFERENCES change_requests(id) ON DELETE RESTRICT,
    kind TEXT NOT NULL,
    path TEXT NOT NULL DEFAULT '',
    start_side TEXT,
    start_line INTEGER,
    end_side TEXT,
    end_line INTEGER,
    resolved BOOLEAN NOT NULL DEFAULT FALSE,
    outdated BOOLEAN NOT NULL DEFAULT FALSE,
    review_state TEXT NOT NULL DEFAULT '',
    review_commit_sha TEXT NOT NULL DEFAULT '',
    original_context JSONB,
    remote_node_id TEXT,
    created_at TIMESTAMPTZ NOT NULL,
    deleted_at TIMESTAMPTZ,
    CONSTRAINT change_request_comment_threads_kind_check CHECK (kind IN ('GENERAL', 'REVIEW', 'FILE', 'LINE')),
    CONSTRAINT change_request_comment_threads_range_check CHECK (
        (start_side IS NULL AND start_line IS NULL AND end_side IS NULL AND end_line IS NULL)
        OR (start_side IN ('base', 'head') AND end_side IN ('base', 'head') AND start_line > 0 AND end_line > 0)
    )
);

COMMENT ON COLUMN change_request_comment_threads.remote_node_id IS 'The code host''s ID of a line or file thread, which replies need. NULL for PR-level comments and review summaries, which have no thread on the code host.';

CREATE INDEX IF NOT EXISTS change_request_comment_threads_chronological
    ON change_request_comment_threads (change_request_id, created_at, id, tenant_id);
CREATE UNIQUE INDEX IF NOT EXISTS change_request_comment_threads_remote
    ON change_request_comment_threads (change_request_id, remote_node_id, tenant_id)
    WHERE remote_node_id IS NOT NULL;

ALTER TABLE change_request_comment_threads ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON change_request_comment_threads;
CREATE POLICY tenant_isolation_policy ON change_request_comment_threads AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

CREATE TABLE IF NOT EXISTS change_request_comments (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    change_request_id BIGINT NOT NULL REFERENCES change_requests(id) ON DELETE RESTRICT,
    thread_id BIGINT NOT NULL REFERENCES change_request_comment_threads(id) ON DELETE RESTRICT,
    author_login TEXT,
    author_account_id TEXT,
    body TEXT NOT NULL,
    external_url TEXT NOT NULL DEFAULT '',
    remote_type TEXT,
    remote_node_id TEXT,
    remote_full_database_id BIGINT,
    synced_hash BYTEA,
    sync_state TEXT NOT NULL DEFAULT 'synced',
    created_at TIMESTAMPTZ NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL,
    deleted_at TIMESTAMPTZ,
    deleted_by TEXT,
    CONSTRAINT change_request_comments_remote_type_check CHECK (remote_type IN ('review_comment', 'issue_comment', 'review')),
    CONSTRAINT change_request_comments_sync_state_check CHECK (sync_state IN ('synced')),
    CONSTRAINT change_request_comments_deleted_by_check CHECK ((deleted_at IS NULL) = (deleted_by IS NULL) AND deleted_by IN ('remote', 'local'))
);

COMMENT ON COLUMN change_request_comments.synced_hash IS 'SHA-256 of the body, with normalized line endings, that Sourcegraph and the code host last agreed on.';
COMMENT ON COLUMN change_request_comments.deleted_by IS 'Whether the comment was deleted on the code host (remote) or in Sourcegraph (local). Only remote deletions are undone when the code host returns the comment again.';

CREATE INDEX IF NOT EXISTS change_request_comments_thread
    ON change_request_comments (thread_id, created_at, id, tenant_id);
CREATE INDEX IF NOT EXISTS change_request_comments_change_request
    ON change_request_comments (change_request_id, tenant_id);
CREATE UNIQUE INDEX IF NOT EXISTS change_request_comments_remote_node
    ON change_request_comments (change_request_id, remote_node_id, tenant_id)
    WHERE remote_node_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS change_request_comments_remote_database_id
    ON change_request_comments (change_request_id, remote_type, remote_full_database_id, tenant_id)
    WHERE remote_full_database_id IS NOT NULL;

ALTER TABLE change_request_comments ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON change_request_comments;
CREATE POLICY tenant_isolation_policy ON change_request_comments AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- Equals synced_at when the last synchronization also merged the comments, so
-- that reads can tell whether a worker without the merge wrote the snapshot.
ALTER TABLE change_requests ADD COLUMN IF NOT EXISTS comments_merged_at TIMESTAMPTZ;
