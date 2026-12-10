CREATE INDEX IF NOT EXISTS change_requests_head_sha_idx
    ON change_requests (tenant_id, external_service_type, code_host_url, external_repository_id, head_sha);
