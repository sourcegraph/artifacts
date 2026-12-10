-- Signals: records from outside Sourcegraph, such as CVE advisories, stored as
-- an index.

-- The registry of signal types. Built-in types are defined in code with their
-- provider kind and written here when a provider of that kind is enabled.
-- Administrators define custom types for push providers.
CREATE TABLE IF NOT EXISTS signal_types (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    name TEXT NOT NULL,
    -- The provider kind that defines the type in code, or NULL for a custom
    -- type.
    builtin_kind TEXT,
    -- Goes up with every change to the type.
    version INTEGER NOT NULL,
    -- The JSON Schema of the type's attributes.
    schema JSONB NOT NULL,
    indexed JSONB NOT NULL DEFAULT '[]',
    no_retrigger TEXT[] NOT NULL DEFAULT '{}',
    ecosystems TEXT[] NOT NULL DEFAULT '{}',
    display JSONB NOT NULL DEFAULT '{}',
    -- The version whose indexed attributes every stored signal of the type
    -- has facets for. It's behind version while a backfill runs.
    indexed_version INTEGER NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT signal_types_name UNIQUE (name, tenant_id)
);

ALTER TABLE signal_types ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON signal_types;
CREATE POLICY tenant_isolation_policy ON signal_types AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));
