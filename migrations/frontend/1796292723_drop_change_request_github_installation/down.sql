ALTER TABLE change_requests ADD COLUMN IF NOT EXISTS github_app_id INTEGER;
ALTER TABLE change_requests ADD COLUMN IF NOT EXISTS github_installation_id BIGINT;
