ALTER TABLE codeintel_indexing_agent_runs ADD COLUMN IF NOT EXISTS coverage_gaps JSONB NOT NULL DEFAULT '[]';

COMMENT ON COLUMN codeintel_indexing_agent_runs.coverage_gaps IS 'Code the saved configuration does not index, as a JSON array of objects with language, root, reason, and bytes. Empty unless outcome is configured.';
