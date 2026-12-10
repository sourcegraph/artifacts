-- Inline review threads were identified by REST IDs: a thread by the ID of its
-- first comment. Identify threads and comments by their GraphQL node IDs, like
-- general comments and review summaries. Only REST IDs are all digits, so
-- converted rows and rows written by newer code are left alone.
--
-- Threads stored before their node IDs were can't be converted. The hourly
-- reconciler resynchronizes open change requests, which restores theirs.
-- Closed and merged change requests get theirs back only when a webhook
-- triggers another synchronization.
DELETE FROM change_request_review_threads t
WHERE t.external_id ~ '^[0-9]+$'
    AND (
        t.node_id IS NULL
        OR EXISTS (SELECT 1 FROM jsonb_array_elements(t.comments) AS c WHERE COALESCE(c->>'node_id', '') = '')
    );

UPDATE change_request_review_threads t
SET external_id = t.node_id,
    comments = (
        SELECT COALESCE(jsonb_agg(jsonb_set(e.c, '{id}', e.c->'node_id') ORDER BY e.ord), '[]'::jsonb)
        FROM jsonb_array_elements(t.comments) WITH ORDINALITY AS e(c, ord)
    )
WHERE t.external_id ~ '^[0-9]+$';
