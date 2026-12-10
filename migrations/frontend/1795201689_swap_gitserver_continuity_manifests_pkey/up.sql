-- Make the tenant_id-last index the preceding migration built the primary key,
-- keeping the constraint name that ON CONFLICT clauses refer to. The swap only
-- happens while the new index still has its temporary name, so rerunning this
-- migration does nothing.
DO $$
BEGIN
    IF to_regclass('gitserver_continuity_manifests_pkey_new') IS NOT NULL THEN
        ALTER TABLE gitserver_continuity_manifests
            DROP CONSTRAINT gitserver_continuity_manifests_pkey,
            ADD CONSTRAINT gitserver_continuity_manifests_pkey PRIMARY KEY USING INDEX gitserver_continuity_manifests_pkey_new;
    END IF;
END
$$;
