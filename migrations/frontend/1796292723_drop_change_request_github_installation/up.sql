-- Nothing reads or writes these since syncing change requests when someone
-- looks at them was removed.
ALTER TABLE change_requests DROP COLUMN IF EXISTS github_installation_id;
ALTER TABLE change_requests DROP COLUMN IF EXISTS github_app_id;
