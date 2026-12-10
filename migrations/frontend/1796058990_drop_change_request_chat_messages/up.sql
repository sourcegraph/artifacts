-- The changeset chat was removed. Drop its messages, and the notifications of
-- chat mentions and new chats, which link to a chat that no longer exists.
DROP TABLE IF EXISTS change_request_chat_messages;

DELETE FROM notifications
WHERE key LIKE 'change_request_chat_mention:%'
    OR key LIKE 'change_request_chat_started:%';
