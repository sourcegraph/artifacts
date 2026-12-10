-- A key the client generates for each comment it writes and sends again when it
-- retries, so that retrying a request whose response was lost doesn't store the
-- comment twice.
ALTER TABLE change_request_comments ADD COLUMN IF NOT EXISTS idempotency_key TEXT;
