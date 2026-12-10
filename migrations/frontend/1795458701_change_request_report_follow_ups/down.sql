DROP INDEX IF EXISTS change_request_reports_parent_idx;

-- Without the column, follow-ups would read as reports of their own.
DO $$
BEGIN
    IF EXISTS (
        SELECT 1 FROM information_schema.columns
        WHERE table_name = 'change_request_reports' AND column_name = 'parent_report_id'
    ) THEN
        DELETE FROM change_request_reports WHERE parent_report_id IS NOT NULL;
    END IF;
END
$$;

ALTER TABLE change_request_reports DROP COLUMN IF EXISTS parent_report_id;
