-- A follow-up is a question about a report and the agent's answer. It is a
-- report row whose parent is the report it asks about.
ALTER TABLE change_request_reports
    ADD COLUMN IF NOT EXISTS parent_report_id BIGINT REFERENCES change_request_reports(id) ON DELETE CASCADE;

CREATE INDEX IF NOT EXISTS change_request_reports_parent_idx
    ON change_request_reports (tenant_id, parent_report_id, id)
    WHERE parent_report_id IS NOT NULL;
