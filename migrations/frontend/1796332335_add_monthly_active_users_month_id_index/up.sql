-- Supports the monthly active user seat queries, which find the first rows of a
-- month in id order. The only other month index leads with tenant_id, so
-- without this one those queries walk the primary key through every earlier
-- month's rows, and the ledger only grows.
CREATE INDEX CONCURRENTLY IF NOT EXISTS monthly_active_users_month_id
    ON monthly_active_users (month, id);
