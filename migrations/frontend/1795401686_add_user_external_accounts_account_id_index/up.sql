-- Lookups by code host account (sign-in, connection ownership checks, webhooks,
-- repository-centric permission syncs) filter on account_id together with
-- some of service_type, service_id and client_id, and scanned the whole table
-- since user_external_accounts_account was dropped. account_id alone narrows
-- them to a few rows, so the other columns would triple the index size
-- without speeding up any of them. tenant_id is left out: single-tenant
-- instances connect as the table owner, so row-level security adds no
-- tenant_id predicate there.
CREATE INDEX CONCURRENTLY IF NOT EXISTS user_external_accounts_account_id
    ON user_external_accounts (account_id)
    WHERE deleted_at IS NULL;
