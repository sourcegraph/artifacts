-- Restore the tenant_id-leading keys and indexes, and the _new indexes the
-- preceding migrations built, so the schema matches the state before the swap.

CREATE UNIQUE INDEX IF NOT EXISTS change_requests_key_old
    ON change_requests (tenant_id, external_service_type, code_host_url, external_repository_id, number);
ALTER TABLE change_requests
    DROP CONSTRAINT IF EXISTS change_requests_key,
    ADD CONSTRAINT change_requests_key UNIQUE USING INDEX change_requests_key_old;
CREATE UNIQUE INDEX IF NOT EXISTS change_requests_key_new
    ON change_requests (external_service_type, code_host_url, external_repository_id, number, tenant_id);
COMMIT AND CHAIN;

CREATE UNIQUE INDEX IF NOT EXISTS change_request_review_threads_pkey_old
    ON change_request_review_threads (tenant_id, change_request_id, external_id);
ALTER TABLE change_request_review_threads
    DROP CONSTRAINT IF EXISTS change_request_review_threads_pkey,
    ADD CONSTRAINT change_request_review_threads_pkey PRIMARY KEY USING INDEX change_request_review_threads_pkey_old;
CREATE UNIQUE INDEX IF NOT EXISTS change_request_review_threads_pkey_new
    ON change_request_review_threads (change_request_id, external_id, tenant_id);
COMMIT AND CHAIN;

CREATE UNIQUE INDEX IF NOT EXISTS change_request_ci_pkey_old
    ON change_request_ci (tenant_id, change_request_id);
ALTER TABLE change_request_ci
    DROP CONSTRAINT IF EXISTS change_request_ci_pkey,
    ADD CONSTRAINT change_request_ci_pkey PRIMARY KEY USING INDEX change_request_ci_pkey_old;
CREATE UNIQUE INDEX IF NOT EXISTS change_request_ci_pkey_new
    ON change_request_ci (change_request_id, tenant_id);
COMMIT AND CHAIN;

CREATE UNIQUE INDEX IF NOT EXISTS change_request_file_groupings_pkey_old
    ON change_request_file_groupings (tenant_id, change_request_id, diff_base_oid, head_oid);
ALTER TABLE change_request_file_groupings
    DROP CONSTRAINT IF EXISTS change_request_file_groupings_pkey,
    ADD CONSTRAINT change_request_file_groupings_pkey PRIMARY KEY USING INDEX change_request_file_groupings_pkey_old;
CREATE UNIQUE INDEX IF NOT EXISTS change_request_file_groupings_pkey_new
    ON change_request_file_groupings (change_request_id, diff_base_oid, head_oid, tenant_id);
COMMIT AND CHAIN;

CREATE INDEX IF NOT EXISTS change_request_analysis_jobs_history_idx
    ON change_request_analysis_jobs (tenant_id, change_request_id, id DESC);

CREATE INDEX IF NOT EXISTS change_request_analysis_jobs_snapshot_idx
    ON change_request_analysis_jobs (tenant_id, change_request_id, base_oid, head_oid, id DESC);
