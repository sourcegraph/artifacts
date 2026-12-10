CREATE UNIQUE INDEX CONCURRENTLY IF NOT EXISTS change_request_comments_idempotency_key
    ON change_request_comments (change_request_id, author_user_id, idempotency_key, tenant_id)
    WHERE idempotency_key IS NOT NULL;
