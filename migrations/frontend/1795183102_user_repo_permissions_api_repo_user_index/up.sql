-- Serves the explicit permissions API's lookups of rows with source 'api' by
-- repository and user, which used user_repo_permissions_source_idx. Sync rows
-- don't match the predicate, so permission syncs never write to this index.
CREATE INDEX CONCURRENTLY IF NOT EXISTS user_repo_permissions_api_repo_id_user_id_idx
    ON user_repo_permissions (repo_id, user_id)
    WHERE source = 'api';
