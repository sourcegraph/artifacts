DROP TABLE IF EXISTS batch_change_agent_pending_inputs;

-- Move compaction cutoffs off steering entries before removing them.
UPDATE batch_change_agent_thread_entries compaction
SET compacted_through_entry_id = (
    SELECT preceding.id FROM batch_change_agent_thread_entries preceding
    WHERE preceding.thread_id = steer.thread_id AND preceding.sequence < steer.sequence
      AND preceding.kind <> 'user_steer'
    ORDER BY preceding.sequence DESC LIMIT 1
)
FROM batch_change_agent_thread_entries steer
WHERE compaction.compacted_through_entry_id = steer.id AND steer.kind = 'user_steer';

-- Steering entries have no representation in the old transcript schema.
DELETE FROM batch_change_agent_thread_entries WHERE kind = 'user_steer';
ALTER TABLE batch_change_agent_thread_entries
    DROP CONSTRAINT IF EXISTS batch_change_agent_thread_entries_kind_check;
ALTER TABLE batch_change_agent_thread_entries
    ADD CONSTRAINT batch_change_agent_thread_entries_kind_check
    CHECK (kind IN ('user_message', 'thinking', 'assistant_text', 'tool_call', 'tool_result', 'compaction', 'error'));
