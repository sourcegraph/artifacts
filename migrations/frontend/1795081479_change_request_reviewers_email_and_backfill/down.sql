-- The backfilled rows match what synchronization stores, so they stay.
ALTER TABLE change_request_reviewers DROP COLUMN IF EXISTS email;
