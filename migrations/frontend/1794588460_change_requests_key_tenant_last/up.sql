-- Dedicated instances connect as the table owner, so row-level security adds
-- no tenant_id predicate and a tenant_id-leading index cannot be used to seek.
-- Build tenant_id-last replacements; a later migration swaps them in.
CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS change_requests_key_new
    ON change_requests (external_service_type, code_host_url, external_repository_id, number, tenant_id);
