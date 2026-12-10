-- The permissions granted to this installation of the GitHub App, as reported
-- by GitHub's installation payloads: a JSON object mapping permission name to
-- access level, e.g. {"contents": "write", "metadata": "read"}.
--
-- These can lag behind github_apps.permissions: when an app requests new
-- permissions, each installation keeps its old grants until the account owner
-- accepts the new ones. Installation access tokens are limited to the
-- installation's grants, so these are what matter when using the token.
--
-- NULL means the permissions have not been fetched yet (for example, installs
-- recorded before this column existed). An empty object means GitHub reported
-- no permissions.
ALTER TABLE github_app_installs ADD COLUMN IF NOT EXISTS permissions jsonb;

ALTER TABLE github_app_installs DROP CONSTRAINT IF EXISTS github_app_installs_permissions_is_object;
ALTER TABLE github_app_installs ADD CONSTRAINT github_app_installs_permissions_is_object
    CHECK (permissions IS NULL OR jsonb_typeof(permissions) = 'object');

-- Whether the installation grants access to "all" repositories of the account
-- or only "selected" ones. NULL means not fetched yet.
ALTER TABLE github_app_installs ADD COLUMN IF NOT EXISTS repository_selection text;
