-- Single-tenant instances connect as the table owner, so row-level security
-- adds no tenant_id predicate. Put tenant_id last so head SHA lookups from
-- commit status webhooks can seek without it.
CREATE INDEX CONCURRENTLY IF NOT EXISTS change_requests_head_sha_lookup_idx
    ON change_requests (external_service_type, code_host_url, external_repository_id, head_sha, tenant_id);
