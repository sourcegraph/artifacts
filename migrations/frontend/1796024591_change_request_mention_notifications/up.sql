-- Notifies a Sourcegraph user mentioned in a comment of a change request.
-- Finished jobs are deleted after a day.
CREATE TABLE IF NOT EXISTS change_request_mention_notification_jobs (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    change_request_id BIGINT NOT NULL REFERENCES change_requests(id) ON DELETE CASCADE,
    comment_id BIGINT NOT NULL REFERENCES change_request_comments(id) ON DELETE CASCADE,
    mentioned_user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    -- When the job sent its Slack message, so that a retry doesn't send it again.
    slack_message_sent_at TIMESTAMP WITH TIME ZONE,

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
    cancel BOOLEAN NOT NULL DEFAULT FALSE,
    -- A comment notifies each mentioned user once, also when it's synchronized again.
    CONSTRAINT change_request_mention_notification_jobs_mention_key UNIQUE (comment_id, mentioned_user_id, tenant_id)
);

ALTER TABLE change_request_mention_notification_jobs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON change_request_mention_notification_jobs;
CREATE POLICY tenant_isolation_policy ON change_request_mention_notification_jobs AS PERMISSIVE FOR ALL TO PUBLIC
    USING (
        (SELECT current_setting('app.current_tenant'::text) = 'workertenant')
        OR tenant_id = (SELECT NULLIF(current_setting('app.current_tenant'::text), 'workertenant')::integer AS current_tenant)
    );

CREATE INDEX IF NOT EXISTS change_request_mention_notification_jobs_dequeue_idx
    ON change_request_mention_notification_jobs (tenant_id, state, process_after, queued_at, id)
    WHERE state IN ('queued', 'errored');

-- Deleting a change request or user deletes their jobs.
CREATE INDEX IF NOT EXISTS change_request_mention_notification_jobs_change_request_idx
    ON change_request_mention_notification_jobs (change_request_id);
CREATE INDEX IF NOT EXISTS change_request_mention_notification_jobs_mentioned_user_idx
    ON change_request_mention_notification_jobs (mentioned_user_id);
