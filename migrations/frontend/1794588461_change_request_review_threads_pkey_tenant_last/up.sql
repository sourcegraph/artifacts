CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS change_request_review_threads_pkey_new
    ON change_request_review_threads (change_request_id, external_id, tenant_id);
