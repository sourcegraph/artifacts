-- Run before U4 publication approvals are enabled, with legacy publication
-- admission paused and workers drained. Requested/observed publication does not
-- distinguish legacy consent from a subsequently revoked standing approval.
-- One row per attended batch change and mode; backfills have no approval identity.
INSERT INTO batch_change_agent_publication_grants
    (tenant_id, user_id, agent_id, mode, repository_ids)
SELECT
    p.tenant_id, p.owner_user_id, p.agent_id, p.mode,
    ARRAY_AGG(DISTINCT p.repo_id ORDER BY p.repo_id)
FROM (
    SELECT
        bc.id AS batch_change_id, bc.tenant_id, a.owner_user_id, a.id AS agent_id,
        c.repo_id,
        -- Preserve the strongest requested or observed mode for this repository.
        CASE
            WHEN (j.job_type = 'publish' AND NOT COALESCE((j.payload->>'draft')::boolean, false))
                OR c.ui_publication_state = 'PUBLISHED'
                OR (c.publication_state = 'PUBLISHED' AND observed.is_draft IS NOT TRUE) THEN 'ready'
            WHEN (j.job_type = 'publish' AND (j.payload->>'draft')::boolean)
                OR c.ui_publication_state = 'DRAFT'
                OR (c.publication_state = 'PUBLISHED' AND observed.is_draft) THEN 'draft'
            WHEN j.job_type = 'push_only' OR c.ui_publication_state = 'PUSHED_ONLY' THEN 'branch'
        END AS mode
    FROM batch_changes AS bc
    JOIN batch_change_agents AS a ON a.id = bc.agent_id AND a.tenant_id = bc.tenant_id
    JOIN changesets AS c ON c.owned_by_batch_change_id = bc.id AND c.tenant_id = bc.tenant_id
    CROSS JOIN LATERAL (
        -- CLOSED replaces the external draft state; provider metadata retains it.
        SELECT c.external_state = 'DRAFT' OR (c.external_state = 'CLOSED' AND
            CASE c.external_service_type
                WHEN 'github' THEN c.metadata @> '{"IsDraft": true}'
                WHEN 'gitlab' THEN c.metadata @> '{"draft": true}' OR c.metadata @> '{"work_in_progress": true}'
                WHEN 'azuredevops' THEN c.metadata @> '{"isDraft": true}'
                WHEN 'gerrit' THEN c.metadata @> '{"change": {"work_in_progress": true}}'
                ELSE false
            END
        ) AS is_draft
    ) AS observed
    LEFT JOIN changeset_jobs AS j ON j.changeset_id = c.id AND j.tenant_id = c.tenant_id
        AND j.job_type IN ('publish', 'push_only') AND j.state IN ('queued', 'processing')
    -- Unattended runs already have an explicit grant, even when its mode is none.
    WHERE a.run_mode = 'attended'
) AS p
WHERE p.mode IS NOT NULL AND NOT EXISTS (
    SELECT 1 FROM batch_change_agent_publication_grants AS g
    WHERE g.tenant_id = p.tenant_id AND g.user_id = p.owner_user_id
        AND g.agent_id = p.agent_id AND g.mode = p.mode
        AND p.repo_id = ANY(g.repository_ids)
)
GROUP BY p.batch_change_id, p.tenant_id, p.agent_id, p.owner_user_id, p.mode;
