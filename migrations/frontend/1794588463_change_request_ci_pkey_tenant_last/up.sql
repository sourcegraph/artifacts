CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS change_request_ci_pkey_new
    ON change_request_ci (change_request_id, tenant_id);
