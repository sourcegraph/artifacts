-- Swap in the tenant_id-last indexes built by the preceding migrations. Keys keep
-- their constraint names, so ON CONFLICT ON CONSTRAINT keeps working.

DO $$
BEGIN
    IF to_regclass('change_requests_key_new') IS NOT NULL THEN
        ALTER TABLE change_requests
            DROP CONSTRAINT IF EXISTS change_requests_key,
            ADD CONSTRAINT change_requests_key UNIQUE USING INDEX change_requests_key_new;
    END IF;
END
$$;
COMMIT AND CHAIN;

DO $$
BEGIN
    IF to_regclass('change_request_review_threads_pkey_new') IS NOT NULL THEN
        ALTER TABLE change_request_review_threads
            DROP CONSTRAINT IF EXISTS change_request_review_threads_pkey,
            ADD CONSTRAINT change_request_review_threads_pkey PRIMARY KEY USING INDEX change_request_review_threads_pkey_new;
    END IF;
END
$$;
COMMIT AND CHAIN;

DO $$
BEGIN
    IF to_regclass('change_request_ci_pkey_new') IS NOT NULL THEN
        ALTER TABLE change_request_ci
            DROP CONSTRAINT IF EXISTS change_request_ci_pkey,
            ADD CONSTRAINT change_request_ci_pkey PRIMARY KEY USING INDEX change_request_ci_pkey_new;
    END IF;
END
$$;
COMMIT AND CHAIN;

DO $$
BEGIN
    IF to_regclass('change_request_file_groupings_pkey_new') IS NOT NULL THEN
        ALTER TABLE change_request_file_groupings
            DROP CONSTRAINT IF EXISTS change_request_file_groupings_pkey,
            ADD CONSTRAINT change_request_file_groupings_pkey PRIMARY KEY USING INDEX change_request_file_groupings_pkey_new;
    END IF;
END
$$;
COMMIT AND CHAIN;

DROP INDEX IF EXISTS change_request_analysis_jobs_history_idx;
DROP INDEX IF EXISTS change_request_analysis_jobs_snapshot_idx;
