ALTER TABLE change_requests DROP COLUMN IF EXISTS comments_merged_at;
DROP TABLE IF EXISTS change_request_comments;
DROP TABLE IF EXISTS change_request_comment_threads;
