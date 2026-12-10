-- Copies the discussions of change requests whose comments were never merged
-- from the change_request_review_threads snapshot into the comment tables, so
-- that they don't depend on another synchronization. The comment tables hold
-- no rows for such change requests yet, so this is a plain copy; the next
-- synchronization merges over it as usual. Running it again does nothing,
-- since it marks the change requests merged.
WITH snapshot AS (
    SELECT t.*, nextval('change_request_comment_threads_id_seq') AS thread_id,
        CASE t.kind WHEN '' THEN 'LINE' ELSE t.kind END AS thread_kind
    FROM change_request_review_threads AS t
    JOIN change_requests AS cr ON cr.id = t.change_request_id
    WHERE cr.comments_merged_at IS NULL AND jsonb_array_length(t.comments) > 0
), threads AS (
    INSERT INTO change_request_comment_threads (
        id, tenant_id, change_request_id, kind, path, start_side, start_line, end_side, end_line,
        resolved, outdated, review_state, review_commit_sha, original_context, remote_node_id, created_at
    )
    SELECT thread_id, tenant_id, change_request_id, thread_kind, path, start_side, start_line, end_side, end_line,
        resolved, outdated, review_state, review_commit_sha, original_context,
        CASE WHEN thread_kind IN ('LINE', 'FILE') THEN external_id END, created_at
    FROM snapshot
), comments AS (
    INSERT INTO change_request_comments (
        tenant_id, change_request_id, thread_id, author_login, author_account_id, body, external_url,
        remote_type, remote_node_id, remote_full_database_id, synced_hash, created_at, updated_at
    )
    -- Posting appended comments to the snapshot, so a comment can appear twice.
    SELECT DISTINCT ON (s.change_request_id, c->>'id')
        s.tenant_id, s.change_request_id, s.thread_id, NULLIF(c->>'login', ''), NULLIF(c->>'account_id', ''),
        c->>'body', COALESCE(c->>'url', ''),
        CASE s.thread_kind WHEN 'GENERAL' THEN 'issue_comment' WHEN 'REVIEW' THEN 'review' ELSE 'review_comment' END,
        c->>'id', NULLIF((c->>'database_id')::bigint, 0),
        sha256(convert_to(replace(c->>'body', E'\r\n', E'\n'), 'UTF8')),
        COALESCE((c->>'created_at')::timestamptz, s.created_at),
        COALESCE((c->>'updated_at')::timestamptz, (c->>'created_at')::timestamptz, s.created_at)
    FROM snapshot AS s, jsonb_array_elements(s.comments) AS c
    ORDER BY s.change_request_id, c->>'id'
)
UPDATE change_requests SET comments_merged_at = synced_at WHERE comments_merged_at IS NULL;
