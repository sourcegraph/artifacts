-- The email that the code host reports for a requested reviewer, if any, to
-- match reviewers to Sourcegraph users by verified email.
ALTER TABLE change_request_reviewers ADD COLUMN IF NOT EXISTS email TEXT;

-- Fill change_request_reviewers for change requests that haven't been
-- synchronized since it was added, from the columns it replaces. The hourly
-- reconciler resynchronizes open change requests, but closed and merged ones
-- only when a webhook triggers another synchronization.
--
-- A requested reviewer must also be in requested_reviewers: submitting a review
-- removed the reviewer there, but not from requested_reviewer_data.
WITH pending AS (
    SELECT cr.*
    FROM change_requests AS cr
    WHERE NOT EXISTS (SELECT 1 FROM change_request_reviewers AS r WHERE r.change_request_id = cr.id)
), requested AS (
    SELECT p.tenant_id, p.id AS change_request_id, u->>'id' AS account_id, u->>'login' AS login,
        NULLIF(u->>'node_id', '') AS node_id, NULLIF(u->>'avatar_url', '') AS avatar_url, NULLIF(u->>'email', '') AS email
    FROM pending AS p
    CROSS JOIN jsonb_array_elements(
        CASE WHEN jsonb_typeof(p.requested_reviewer_data) = 'array' THEN p.requested_reviewer_data ELSE '[]'::jsonb END
    ) AS u
    WHERE u->>'id' IS NOT NULL AND COALESCE(u->>'login', '') <> ''
        AND lower(u->>'login') IN (SELECT lower(login) FROM unnest(p.requested_reviewers) AS login)
), reviewed AS (
    SELECT p.tenant_id, p.id AS change_request_id, r->>'id' AS account_id, r->>'login' AS login, r->>'state' AS state,
        NULLIF(r->>'body', '') AS body, NULLIF(r->>'commit_sha', '') AS commit_sha, (r->>'submitted_at')::timestamptz AS submitted_at
    FROM pending AS p
    CROSS JOIN jsonb_array_elements(p.reviews) AS r
    WHERE COALESCE(r->>'id', '') <> '' AND r->>'state' IN ('APPROVED', 'CHANGES_REQUESTED')
)
INSERT INTO change_request_reviewers (
    tenant_id, change_request_id, account_external_id, login, node_id, avatar_url, email, requested,
    review_state, review_body, review_commit_sha, reviewed_at
)
SELECT
    COALESCE(q.tenant_id, v.tenant_id), COALESCE(q.change_request_id, v.change_request_id),
    COALESCE(q.account_id, v.account_id), COALESCE(q.login, v.login), q.node_id, q.avatar_url, q.email, q.account_id IS NOT NULL,
    v.state, v.body, v.commit_sha, v.submitted_at
FROM requested AS q
FULL OUTER JOIN reviewed AS v ON v.change_request_id = q.change_request_id AND v.account_id = q.account_id
ON CONFLICT ON CONSTRAINT change_request_reviewers_pkey DO NOTHING;
