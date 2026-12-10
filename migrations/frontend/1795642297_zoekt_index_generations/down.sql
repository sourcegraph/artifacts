ALTER TABLE zoekt_repos
    DROP COLUMN IF EXISTS last_index_attempt_at,
    DROP COLUMN IF EXISTS failed_index_attempts,
    DROP COLUMN IF EXISTS refs_indexed_at,
    DROP COLUMN IF EXISTS index_corrupted_at;
DROP TABLE IF EXISTS zoekt_index_history;
DROP TABLE IF EXISTS zoekt_index_jobs;
DROP TABLE IF EXISTS zoekt_replica_sessions;
DROP TABLE IF EXISTS zoekt_activation_counters;
DROP TABLE IF EXISTS zoekt_generations;
