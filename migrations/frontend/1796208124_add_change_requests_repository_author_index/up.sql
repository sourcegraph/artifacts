-- Serves the latest change requests of an author in a repository, which rank
-- the reviewers suggested for their changesets, without reading all of the
-- repository's change requests.
CREATE INDEX CONCURRENTLY IF NOT EXISTS change_requests_repository_author_idx
    ON change_requests (external_service_type, code_host_url, external_repository_id, author_external_id, external_created_at DESC, id DESC, tenant_id);
