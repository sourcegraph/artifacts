-- Indexes of these tables end with tenant_id: dedicated instances connect as
-- the table owner, so row-level security adds no tenant_id predicate and a
-- tenant_id-leading index could not be used to seek.

-- Distinct label names of a tenant. A label filter value is a name, so "bug" is
-- one ID however many repositories use it. Names match case-insensitively
-- through name_lower: plain text equality is leakproof, so unlike citext, it can
-- also use the unique index under row-level security. Rows are never deleted:
-- their number is bounded by the tenant's distinct names, and change requests
-- and repository labels reference them.
CREATE TABLE IF NOT EXISTS change_request_label_names (
    id SERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    name TEXT NOT NULL,
    name_lower TEXT GENERATED ALWAYS AS (lower(name)) STORED,
    CONSTRAINT change_request_label_names_key UNIQUE (name_lower, tenant_id)
);

COMMENT ON COLUMN change_request_label_names.name IS 'The spelling the name was first seen with. Repository labels keep each repository''s spelling.';

ALTER TABLE change_request_label_names ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON change_request_label_names;
CREATE POLICY tenant_isolation_policy ON change_request_label_names AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- The labels of each change request. Filters look up change requests by label
-- through the second index. Unlike array operators, integer equality is
-- leakproof, so both indexes also serve queries under row-level security.
-- Synchronization replaces a change request's rows.
CREATE TABLE IF NOT EXISTS change_request_labels (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    change_request_id BIGINT NOT NULL REFERENCES change_requests(id) ON DELETE CASCADE,
    label_id INTEGER NOT NULL REFERENCES change_request_label_names(id),
    CONSTRAINT change_request_labels_pkey PRIMARY KEY (change_request_id, label_id, tenant_id)
);

CREATE INDEX IF NOT EXISTS change_request_labels_label_idx
    ON change_request_labels (label_id, change_request_id, tenant_id);

ALTER TABLE change_request_labels ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON change_request_labels;
CREATE POLICY tenant_isolation_policy ON change_request_labels AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- The code host's metadata of a label in a code-host repository, for display
-- and suggestions. Keyed by the code-host repository like change_requests,
-- because repo_id is NULL while the repository isn't on Sourcegraph. Rows only
-- decorate change_request_labels: synchronization refreshes them, and the
-- review janitor deletes those that no change request of the repository uses.
CREATE TABLE IF NOT EXISTS change_request_repository_labels (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    external_service_type TEXT NOT NULL,
    code_host_url TEXT NOT NULL,
    external_repository_id TEXT NOT NULL,
    label_id INTEGER NOT NULL REFERENCES change_request_label_names(id),
    repo_id INTEGER REFERENCES repo(id) ON DELETE SET NULL,
    name TEXT NOT NULL,
    color TEXT,
    description TEXT,
    external_id TEXT,
    last_seen_at TIMESTAMP WITH TIME ZONE NOT NULL DEFAULT NOW(),
    CONSTRAINT change_request_repository_labels_pkey PRIMARY KEY (external_service_type, code_host_url, external_repository_id, label_id, tenant_id)
);

COMMENT ON COLUMN change_request_repository_labels.repo_id IS 'The Sourcegraph repository, which enforces repository permissions on suggestions. Copied from the latest synchronized change request of the repository.';
COMMENT ON COLUMN change_request_repository_labels.name IS 'The label''s spelling in this repository.';
COMMENT ON COLUMN change_request_repository_labels.color IS 'Lowercase #rrggbb color, or NULL if the code host has none.';
COMMENT ON COLUMN change_request_repository_labels.external_id IS 'The code host''s ID of the label, which survives renames.';

CREATE INDEX IF NOT EXISTS change_request_repository_labels_label_idx
    ON change_request_repository_labels (label_id, tenant_id);
-- Keeps the foreign key check fast when repositories are deleted.
CREATE INDEX IF NOT EXISTS change_request_repository_labels_repo_id_idx
    ON change_request_repository_labels (repo_id);

ALTER TABLE change_request_repository_labels ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON change_request_repository_labels;
CREATE POLICY tenant_isolation_policy ON change_request_repository_labels AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));
