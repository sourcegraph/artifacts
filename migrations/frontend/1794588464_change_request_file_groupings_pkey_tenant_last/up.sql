CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS change_request_file_groupings_pkey_new
    ON change_request_file_groupings (change_request_id, diff_base_oid, head_oid, tenant_id);
