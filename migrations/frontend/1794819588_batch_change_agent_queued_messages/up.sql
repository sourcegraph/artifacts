CREATE TABLE IF NOT EXISTS batch_change_agent_queued_messages (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    thread_id INTEGER NOT NULL REFERENCES batch_change_agent_threads(id) ON DELETE CASCADE,
    author_user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    text TEXT NOT NULL,
    content JSONB NOT NULL DEFAULT '[]'::jsonb,
    created_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    updated_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW()
);

COMMENT ON TABLE batch_change_agent_queued_messages IS 'User messages waiting for a busy agent thread. The oldest one becomes a transcript entry when the thread goes idle.';

CREATE INDEX IF NOT EXISTS batch_change_agent_queued_messages_thread_idx
    ON batch_change_agent_queued_messages (tenant_id, thread_id, id);

CREATE INDEX IF NOT EXISTS batch_change_agent_queued_messages_author_idx
    ON batch_change_agent_queued_messages (tenant_id, author_user_id);

ALTER TABLE batch_change_agent_queued_messages ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON batch_change_agent_queued_messages;
CREATE POLICY tenant_isolation_policy ON batch_change_agent_queued_messages AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT (current_setting('app.current_tenant'::text))::integer AS current_tenant));
