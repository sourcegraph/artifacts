-- Lists and counts of a user's active notifications, most recent occurrence
-- first. Single-tenant and dedicated instances connect as the table owner, so
-- row-level security adds no tenant_id predicate. A user ID belongs to one
-- tenant, so tenant_id goes last and lookups seek on user_id alone.
CREATE INDEX CONCURRENTLY IF NOT EXISTS notifications_active_user_occurrence_idx
    ON notifications (user_id, last_occurred_at DESC, id DESC, tenant_id)
    WHERE dismissed_at IS NULL AND user_id IS NOT NULL;
