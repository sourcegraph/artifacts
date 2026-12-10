ALTER TABLE lsif_index_configuration DROP COLUMN IF EXISTS indexing_agent_run_id;

DROP TABLE IF EXISTS codeintel_indexing_agent_run_steps;
DROP TABLE IF EXISTS codeintel_indexing_agent_runs;
