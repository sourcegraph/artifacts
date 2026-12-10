-- When the application connects as the table owner, row-level security adds no
-- tenant_id predicate, so the primary key (tenant_id, repo_id) cannot serve
-- gitserver's lookups by repo_id and PostgreSQL scans the whole index for each
-- one. Build the tenant_id-last replacement; the next migration makes it the
-- primary key.
CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS gitserver_continuity_manifests_pkey_new
    ON gitserver_continuity_manifests (repo_id, tenant_id);
