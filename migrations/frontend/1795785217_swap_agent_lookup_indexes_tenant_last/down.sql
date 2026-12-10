-- Give the tenant_id-last indexes back the temporary names the preceding
-- migrations created them with, and restore the tenant_id-first indexes.
DO $$
BEGIN
    IF to_regclass('changesets_owned_by_batch_change_id_tenant_last') IS NULL THEN
        ALTER INDEX IF EXISTS changesets_owned_by_batch_change_id RENAME TO changesets_owned_by_batch_change_id_tenant_last;
    END IF;
    IF to_regclass('batch_changes_one_active_agent_tenant_last') IS NULL THEN
        ALTER INDEX IF EXISTS batch_changes_one_active_agent_idx RENAME TO batch_changes_one_active_agent_tenant_last;
    END IF;
    IF to_regclass('batch_change_agent_spec_drafts_agent_version_tenant_last') IS NULL THEN
        ALTER INDEX IF EXISTS batch_change_agent_spec_drafts_agent_version_idx RENAME TO batch_change_agent_spec_drafts_agent_version_tenant_last;
    END IF;
END
$$;
CREATE INDEX IF NOT EXISTS changesets_owned_by_batch_change_id
    ON changesets (tenant_id, owned_by_batch_change_id)
    WHERE owned_by_batch_change_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS batch_changes_one_active_agent_idx
    ON batch_changes (tenant_id, agent_id)
    WHERE agent_id IS NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS batch_change_agent_spec_drafts_agent_version_idx
    ON batch_change_agent_spec_drafts (tenant_id, agent_id, version);
