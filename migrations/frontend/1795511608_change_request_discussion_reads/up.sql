CREATE TABLE IF NOT EXISTS change_request_discussion_reads (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    change_request_id BIGINT NOT NULL REFERENCES change_requests(id) ON DELETE CASCADE,
    user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    last_read_comment_id BIGINT NOT NULL,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT change_request_discussion_reads_user UNIQUE (tenant_id, change_request_id, user_id)
);

COMMENT ON COLUMN change_request_discussion_reads.last_read_comment_id IS 'Row ID in change_request_comments of the newest comment the user has seen. Row IDs follow the order in which Sourcegraph stored the comments, not their code-host timestamps.';

-- Deleting a user deletes their read positions.
CREATE INDEX IF NOT EXISTS change_request_discussion_reads_user_id
    ON change_request_discussion_reads (user_id, tenant_id);

ALTER TABLE change_request_discussion_reads ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON change_request_discussion_reads;
CREATE POLICY tenant_isolation_policy ON change_request_discussion_reads AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));
