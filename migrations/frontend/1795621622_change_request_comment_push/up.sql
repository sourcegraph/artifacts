-- Comments written in Sourcegraph are stored first and pushed to the code host
-- in the background. sync_state is pending until the code host has the
-- comment's latest text or deletion, and failed if it refused it.
ALTER TABLE change_request_comments DROP CONSTRAINT IF EXISTS change_request_comments_sync_state_check;
ALTER TABLE change_request_comments ADD CONSTRAINT change_request_comments_sync_state_check
    CHECK (sync_state IN ('synced', 'pending', 'failed'));
ALTER TABLE change_request_comments ADD COLUMN IF NOT EXISTS sync_error TEXT;

COMMENT ON COLUMN change_request_comments.sync_error IS 'Why pushing the comment to the code host failed, while sync_state is failed.';

-- The head commit that the lines of a thread started in Sourcegraph refer to.
ALTER TABLE change_request_comment_threads ADD COLUMN IF NOT EXISTS head_sha TEXT;

-- Pushes a comment to the code host. A job only names the comment: the worker
-- makes the code host match the comment's current state.
CREATE TABLE IF NOT EXISTS change_request_comment_push_jobs (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    comment_id BIGINT NOT NULL REFERENCES change_request_comments(id) ON DELETE CASCADE,

    state TEXT NOT NULL DEFAULT 'queued',
    queued_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    started_at TIMESTAMP WITH TIME ZONE,
    finished_at TIMESTAMP WITH TIME ZONE,
    process_after TIMESTAMP WITH TIME ZONE,
    num_resets INTEGER NOT NULL DEFAULT 0,
    num_failures INTEGER NOT NULL DEFAULT 0,
    last_heartbeat_at TIMESTAMP WITH TIME ZONE,
    execution_logs JSON[],
    worker_hostname TEXT NOT NULL DEFAULT '',
    failure_message TEXT,
    cancel BOOLEAN NOT NULL DEFAULT FALSE
);

ALTER TABLE change_request_comment_push_jobs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON change_request_comment_push_jobs;
CREATE POLICY tenant_isolation_policy ON change_request_comment_push_jobs AS PERMISSIVE FOR ALL TO PUBLIC
    USING (
        (SELECT current_setting('app.current_tenant'::text) = 'workertenant')
        OR tenant_id = (SELECT NULLIF(current_setting('app.current_tenant'::text), 'workertenant')::integer AS current_tenant)
    );

CREATE INDEX IF NOT EXISTS change_request_comment_push_jobs_dequeue_idx
    ON change_request_comment_push_jobs (tenant_id, state, process_after, queued_at, id)
    WHERE state IN ('queued', 'errored');

CREATE INDEX IF NOT EXISTS change_request_comment_push_jobs_comment_idx
    ON change_request_comment_push_jobs (comment_id);
