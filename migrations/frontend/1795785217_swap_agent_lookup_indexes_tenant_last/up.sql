-- Replace the tenant_id-first indexes with the tenant_id-last ones the
-- preceding migrations built, keeping the original names. Each rename only
-- happens while the new index still has its temporary name, so rerunning this
-- migration does not drop a replacement.
DO $$
BEGIN
    IF to_regclass('changesets_owned_by_batch_change_id_tenant_last') IS NOT NULL THEN
        DROP INDEX IF EXISTS changesets_owned_by_batch_change_id;
        ALTER INDEX changesets_owned_by_batch_change_id_tenant_last RENAME TO changesets_owned_by_batch_change_id;
    END IF;
    IF to_regclass('batch_changes_one_active_agent_tenant_last') IS NOT NULL THEN
        DROP INDEX IF EXISTS batch_changes_one_active_agent_idx;
        ALTER INDEX batch_changes_one_active_agent_tenant_last RENAME TO batch_changes_one_active_agent_idx;
    END IF;
    IF to_regclass('batch_change_agent_spec_drafts_agent_version_tenant_last') IS NOT NULL THEN
        DROP INDEX IF EXISTS batch_change_agent_spec_drafts_agent_version_idx;
        ALTER INDEX batch_change_agent_spec_drafts_agent_version_tenant_last RENAME TO batch_change_agent_spec_drafts_agent_version_idx;
    END IF;
END
$$;
