-- Lists and counts of the active administrator notifications, most recent
-- occurrence first. Each tenant has only a few, so tenant_id goes first:
-- under row-level security the list seeks to the tenant's rows in order,
-- and owner connections sort the single tenant's few rows.
CREATE INDEX CONCURRENTLY IF NOT EXISTS notifications_active_site_occurrence_idx
    ON notifications (tenant_id, last_occurred_at DESC, id DESC)
    WHERE dismissed_at IS NULL AND user_id IS NULL;
