ALTER TABLE github_app_installs DROP CONSTRAINT IF EXISTS github_app_installs_permissions_is_object;
ALTER TABLE github_app_installs DROP COLUMN IF EXISTS permissions;
ALTER TABLE github_app_installs DROP COLUMN IF EXISTS repository_selection;
