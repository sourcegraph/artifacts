-- Serves a user's recent report prompts across change requests, which the
-- creator index can't because it starts with the change request.
CREATE INDEX CONCURRENTLY IF NOT EXISTS change_request_reports_user_idx
    ON change_request_reports (tenant_id, user_id, id DESC);
