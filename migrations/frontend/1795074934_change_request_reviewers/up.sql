-- The code-host accounts that each change request requests a review from,
-- that reviewed it, or both: one row per account, so that a pending request
-- and the account's latest review never disagree about who the reviewer is.
-- Accounts are identified by their code-host IDs, so renaming an account keeps
-- its row; the profile columns are only for display and login filters.
-- Synchronization replaces a change request's rows. Team requests stay in
-- change_request_requested_teams.
CREATE TABLE IF NOT EXISTS change_request_reviewers (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    change_request_id BIGINT NOT NULL REFERENCES change_requests(id) ON DELETE CASCADE,
    account_external_id TEXT NOT NULL,
    login TEXT NOT NULL,
    node_id TEXT,
    avatar_url TEXT,
    requested BOOLEAN NOT NULL DEFAULT FALSE,
    review_state TEXT,
    review_body TEXT,
    review_commit_sha TEXT,
    reviewed_at TIMESTAMP WITH TIME ZONE,
    CONSTRAINT change_request_reviewers_pkey PRIMARY KEY (change_request_id, account_external_id, tenant_id),
    CONSTRAINT change_request_reviewers_check CHECK (requested OR review_state IS NOT NULL)
);

COMMENT ON COLUMN change_request_reviewers.requested IS 'Whether the code host currently requests a review from the account. A re-requested reviewer keeps their earlier review.';
COMMENT ON COLUMN change_request_reviewers.review_state IS 'The state of the account''s latest approving or change-requesting review: APPROVED or CHANGES_REQUESTED. NULL if the account has none.';

-- Finds the change requests that request a review from an account.
CREATE INDEX IF NOT EXISTS change_request_reviewers_requested_idx
    ON change_request_reviewers (account_external_id, change_request_id, tenant_id)
    WHERE requested;

ALTER TABLE change_request_reviewers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON change_request_reviewers;
CREATE POLICY tenant_isolation_policy ON change_request_reviewers AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));
