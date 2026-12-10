ALTER TABLE change_request_review_notification_jobs
    ADD COLUMN IF NOT EXISTS nudge boolean NOT NULL DEFAULT false;

COMMENT ON COLUMN change_request_review_notification_jobs.nudge IS 'Whether the change request''s author nudged the reviewer to review, rather than the review being requested.';
