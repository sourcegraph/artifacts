DROP INDEX IF EXISTS change_request_comments_author_user;
ALTER TABLE change_request_comments DROP COLUMN IF EXISTS author_user_id;
