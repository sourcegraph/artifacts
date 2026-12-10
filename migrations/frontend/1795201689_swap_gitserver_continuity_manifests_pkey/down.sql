-- Restore the tenant_id-first primary key and give the tenant_id-last index
-- back the temporary name the preceding migration created it with.
DO $$
BEGIN
    IF to_regclass('gitserver_continuity_manifests_pkey_new') IS NULL THEN
        CREATE UNIQUE INDEX gitserver_continuity_manifests_pkey_old
            ON gitserver_continuity_manifests (tenant_id, repo_id);
        ALTER TABLE gitserver_continuity_manifests
            DROP CONSTRAINT gitserver_continuity_manifests_pkey,
            ADD CONSTRAINT gitserver_continuity_manifests_pkey PRIMARY KEY USING INDEX gitserver_continuity_manifests_pkey_old;
        CREATE UNIQUE INDEX gitserver_continuity_manifests_pkey_new
            ON gitserver_continuity_manifests (repo_id, tenant_id);
    END IF;
END
$$;
