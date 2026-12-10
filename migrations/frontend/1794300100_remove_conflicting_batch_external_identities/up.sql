-- An external identity must belong to one Sourcegraph user, independent of the
-- purpose for which it was connected. Preserve the sign-in owner when legacy
-- Batch Changes linking allowed another user to connect the same identity.
-- Foreign keys cascade deletion to the linked user_credentials and per-account
-- user_repo_permissions. Notify affected users once and leave other grants owned
-- by the same user untouched.
WITH conflicting_accounts AS MATERIALIZED (
    SELECT batches.id, batches.tenant_id, batches.user_id
    FROM user_external_accounts AS batches
    WHERE batches.kind = 'BATCH_CHANGES'
      AND EXISTS (
          SELECT 1 FROM user_external_accounts AS auth
          WHERE auth.tenant_id = batches.tenant_id
            AND auth.service_type = batches.service_type
            AND auth.service_id = batches.service_id
            AND auth.client_id = batches.client_id
            AND auth.account_id = batches.account_id
            AND auth.kind = 'AUTH'
            AND auth.deleted_at IS NULL
            AND auth.user_id <> batches.user_id
      )
), notified AS (
    INSERT INTO notifications (tenant_id, user_id, key, kind, severity, title, message, href)
    SELECT DISTINCT
        tenant_id,
        user_id,
        '__user_notification__:' || user_id || ':batch_changes_credential_removed',
        'batch_changes_credential_removed',
        'warning',
        'Your Batch Changes code host credential was removed',
        'This credential used a code host identity connected to another Sourcegraph account. Reconnect with an identity associated with this account to continue publishing changesets.',
        '/user/settings/batch-changes'
    FROM conflicting_accounts
    ON CONFLICT ON CONSTRAINT notifications_tenant_key_unique DO NOTHING
)
DELETE FROM user_external_accounts AS batches
USING conflicting_accounts
WHERE batches.id = conflicting_accounts.id;
