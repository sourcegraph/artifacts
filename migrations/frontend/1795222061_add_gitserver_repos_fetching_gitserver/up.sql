ALTER TABLE gitserver_repos ADD COLUMN IF NOT EXISTS fetching_gitserver text;
ALTER TABLE gitserver_repos ADD COLUMN IF NOT EXISTS fetching_since timestamp with time zone;

COMMENT ON COLUMN gitserver_repos.fetching_gitserver IS 'With gitserver continuity, the gitserver address the worker sent the repository''s fetch or clone to and has not seen finish. Fetch jobs and clone progress go to it while fetching_since is recent.';
COMMENT ON COLUMN gitserver_repos.fetching_since IS 'When the worker sent the fetch or clone to fetching_gitserver.';
