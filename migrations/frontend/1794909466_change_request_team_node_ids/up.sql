-- The team's GraphQL node ID, which GitHub's GraphQL API takes to request a
-- review from the team. Empty until a synchronization that requests the team
-- records it.
ALTER TABLE change_request_teams ADD COLUMN IF NOT EXISTS node_id TEXT NOT NULL DEFAULT '';
