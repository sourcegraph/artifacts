-- Every query that filters on source also filters on repo_id or user_id, and
-- user_repo_permissions_api_repo_id_user_id_idx serves those for source 'api'.
-- On an indexed column with two or three values, this index bloated to tens of
-- gigabytes from permission sync writes.
DROP INDEX IF EXISTS user_repo_permissions_source_idx;
