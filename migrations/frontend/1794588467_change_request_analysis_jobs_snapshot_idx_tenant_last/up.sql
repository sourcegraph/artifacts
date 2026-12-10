CREATE INDEX CONCURRENTLY IF NOT EXISTS change_request_analysis_jobs_snapshot_lookup_idx
    ON change_request_analysis_jobs (change_request_id, base_oid, head_oid, id DESC, tenant_id);
