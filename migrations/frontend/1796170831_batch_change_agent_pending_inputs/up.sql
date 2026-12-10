CREATE TABLE IF NOT EXISTS batch_change_agent_pending_inputs (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    thread_id INTEGER NOT NULL REFERENCES batch_change_agent_threads(id) ON DELETE CASCADE,
    target_entry_id BIGINT NOT NULL REFERENCES batch_change_agent_thread_entries(id) ON DELETE CASCADE,
    author_user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
    client_id TEXT NOT NULL,
    text TEXT NOT NULL,
    state TEXT NOT NULL DEFAULT 'pending',
    recorded_entry_id BIGINT REFERENCES batch_change_agent_thread_entries(id),
    created_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    CONSTRAINT batch_change_agent_pending_inputs_state_check
        CHECK (state IN ('pending', 'recorded', 'withdrawn', 'returned')),
    CONSTRAINT batch_change_agent_pending_inputs_recorded_entry_check
        CHECK ((state = 'recorded') = (recorded_entry_id IS NOT NULL))
);

-- Keep the receipt for the full submission lifetime, including after delivery.
CREATE UNIQUE INDEX IF NOT EXISTS batch_change_agent_pending_inputs_thread_client_idx
    ON batch_change_agent_pending_inputs (tenant_id, thread_id, client_id);

ALTER TABLE batch_change_agent_pending_inputs ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON batch_change_agent_pending_inputs;
CREATE POLICY tenant_isolation_policy ON batch_change_agent_pending_inputs AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

ALTER TABLE batch_change_agent_thread_entries
    DROP CONSTRAINT IF EXISTS batch_change_agent_thread_entries_kind_check;
ALTER TABLE batch_change_agent_thread_entries
    ADD CONSTRAINT batch_change_agent_thread_entries_kind_check
    CHECK (kind IN ('user_message', 'user_steer', 'thinking', 'assistant_text', 'tool_call', 'tool_result', 'compaction', 'error'));
