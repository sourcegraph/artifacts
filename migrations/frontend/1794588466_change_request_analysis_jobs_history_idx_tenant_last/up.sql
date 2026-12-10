CREATE INDEX CONCURRENTLY IF NOT EXISTS change_request_analysis_jobs_history_lookup_idx
    ON change_request_analysis_jobs (change_request_id, id DESC, tenant_id);
