-- A configured source of signals. One row per provider instance per tenant.
CREATE TABLE IF NOT EXISTS signal_providers (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    kind TEXT NOT NULL,
    name TEXT NOT NULL,
    enabled BOOLEAN NOT NULL DEFAULT false,
    -- The configuration as JSON, encrypted with the keyring's external service
    -- key when the instance configures one. An empty key ID means plaintext.
    encrypted_config TEXT NOT NULL DEFAULT '{}',
    encryption_key_id TEXT NOT NULL DEFAULT '',
    -- How long a pull provider waits after catching up before it pulls again.
    sync_interval_seconds INTEGER NOT NULL DEFAULT 3600,
    -- pending, baselining, live or rebaselining.
    state TEXT NOT NULL DEFAULT 'pending',
    sync_cursor JSONB,
    -- The normalizer version of the provider's stored signals. A pull provider
    -- whose normalizer is newer derives its signals again.
    normalizer_version INTEGER NOT NULL DEFAULT 0,
    retrigger BOOLEAN NOT NULL DEFAULT true,
    -- Health. last_synced_at is when a pulled page or a push last committed,
    -- and last_caught_up_at when a pull last caught up with its upstream,
    -- which schedules the next pull.
    last_synced_at TIMESTAMPTZ,
    last_caught_up_at TIMESTAMPTZ,
    last_error TEXT,
    last_error_at TIMESTAMPTZ,
    -- Records skipped because they couldn't be normalized or didn't match
    -- their signal type's schema, since the provider was created.
    skipped_count BIGINT NOT NULL DEFAULT 0,
    -- Counts of operation outcomes, such as created and unchanged, since the
    -- provider was created.
    outcome_counts JSONB NOT NULL DEFAULT '{}',
    -- When the provider was deleted. Reads skip a deleted provider and its
    -- signals, which a janitor removes in batches before the provider itself,
    -- so one delete never removes gigabytes in one transaction.
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE signal_providers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON signal_providers;
CREATE POLICY tenant_isolation_policy ON signal_providers AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- Names are unique among providers that aren't deleted, so a provider can be
-- created again while the janitor removes the deleted one's signals.
CREATE UNIQUE INDEX IF NOT EXISTS signal_providers_name ON signal_providers (kind, name, tenant_id) WHERE deleted_at IS NULL;

-- The per-tenant generation counter. Every change to the index takes the next
-- generation from this row just before it commits, so generations commit in
-- order and consumers can use them as a cursor.
CREATE TABLE IF NOT EXISTS signal_index_state (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer PRIMARY KEY,
    generation BIGINT NOT NULL DEFAULT 0
);

ALTER TABLE signal_index_state ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON signal_index_state;
CREATE POLICY tenant_isolation_policy ON signal_index_state AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- The identity and current state of each signal.
CREATE TABLE IF NOT EXISTS signals (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    provider_id BIGINT NOT NULL REFERENCES signal_providers(id) ON DELETE CASCADE,
    signal_type TEXT NOT NULL,
    idempotency_key TEXT NOT NULL,
    title TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    attributes JSONB NOT NULL DEFAULT '{}',
    withdrawn BOOLEAN NOT NULL DEFAULT false,
    -- The repository the signal is about, for the rare signals that belong to
    -- one, such as a finding a scanner pushed. Only viewers who can see the
    -- repository can see the signal.
    repo_id INTEGER REFERENCES repo(id) ON DELETE CASCADE,
    content_hash BYTEA NOT NULL,
    -- The hash of the content without the attributes that the signal type
    -- marks as not re-triggering. An update that leaves it unchanged never
    -- starts actions.
    trigger_hash BYTEA NOT NULL,
    revision_time TIMESTAMPTZ,
    revision_seq BIGINT,
    generation BIGINT NOT NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT signals_identity UNIQUE (provider_id, signal_type, idempotency_key, tenant_id),
    -- A signal type can't be deleted while signals use it.
    CONSTRAINT signals_signal_type_fkey FOREIGN KEY (signal_type, tenant_id) REFERENCES signal_types (name, tenant_id)
);

ALTER TABLE signals ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON signals;
CREATE POLICY tenant_isolation_policy ON signals AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- Looks a signal up by its key across providers, such as an OSV ID.
CREATE INDEX IF NOT EXISTS signals_key_idx ON signals (idempotency_key, tenant_id);
-- Lists signals by their last change, newest first.
CREATE INDEX IF NOT EXISTS signals_generation_idx ON signals (generation, tenant_id);
-- Filters signals by when they last changed.
CREATE INDEX IF NOT EXISTS signals_updated_at_idx ON signals (updated_at, tenant_id);
CREATE INDEX IF NOT EXISTS signals_repo_idx ON signals (repo_id, tenant_id) WHERE repo_id IS NOT NULL;
-- Filters signals by type, newest first, and finds a type's signals when it's
-- deleted.
CREATE INDEX IF NOT EXISTS signals_type_idx ON signals (signal_type, tenant_id, generation);

-- Append-only history. A create or a real change appends one revision.
CREATE TABLE IF NOT EXISTS signal_revisions (
    id BIGSERIAL PRIMARY KEY,
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    signal_id BIGINT NOT NULL REFERENCES signals(id) ON DELETE CASCADE,
    provider_id BIGINT NOT NULL REFERENCES signal_providers(id) ON DELETE CASCADE,
    generation BIGINT NOT NULL,
    operation TEXT NOT NULL,
    origin TEXT NOT NULL,
    content_hash BYTEA NOT NULL,
    revision_time TIMESTAMPTZ,
    revision_seq BIGINT,
    retrigger BOOLEAN NOT NULL,
    baseline BOOLEAN NOT NULL,
    normalizer_version INTEGER NOT NULL,
    -- The version of the signal type the record was validated against.
    type_version INTEGER NOT NULL DEFAULT 0,
    -- The account that pushed the revision, for pushed signals.
    pushed_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
    -- The normalized record of this revision, once a later revision replaces
    -- it. The current revision's record is the signal's current state, which
    -- signals, signal_facets and signal_subjects already hold.
    record JSONB,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

ALTER TABLE signal_revisions ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON signal_revisions;
CREATE POLICY tenant_isolation_policy ON signal_revisions AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

CREATE INDEX IF NOT EXISTS signal_revisions_generation_idx ON signal_revisions (generation, tenant_id);
CREATE INDEX IF NOT EXISTS signal_revisions_signal_idx ON signal_revisions (signal_id, id, tenant_id);
-- Deletes a provider's revisions with the provider.
CREATE INDEX IF NOT EXISTS signal_revisions_provider_idx ON signal_revisions (provider_id, tenant_id, generation);
-- Clears the accounts of deleted users from the revisions they pushed.
CREATE INDEX IF NOT EXISTS signal_revisions_pushed_by_idx ON signal_revisions (pushed_by) WHERE pushed_by IS NOT NULL;

-- Typed values of the attributes that a signal type marks as indexed. An
-- attribute can have several values, such as several aliases. Ordered
-- enumerations, such as severity, store their rank in value_number.
CREATE TABLE IF NOT EXISTS signal_facets (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    signal_id BIGINT NOT NULL REFERENCES signals(id) ON DELETE CASCADE,
    ordinal INTEGER NOT NULL,
    signal_type TEXT NOT NULL,
    key TEXT NOT NULL,
    value_text TEXT,
    value_number DOUBLE PRECISION,
    value_time TIMESTAMPTZ,
    PRIMARY KEY (signal_id, ordinal, tenant_id)
);

ALTER TABLE signal_facets ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON signal_facets;
CREATE POLICY tenant_isolation_policy ON signal_facets AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- The indexes leave out signal_id, so the many rows that share a value
-- deduplicate into one index entry.
CREATE INDEX IF NOT EXISTS signal_facets_text_idx
    ON signal_facets (signal_type, key, value_text, tenant_id) WHERE value_text IS NOT NULL;
CREATE INDEX IF NOT EXISTS signal_facets_number_idx
    ON signal_facets (signal_type, key, value_number, tenant_id) WHERE value_number IS NOT NULL;
CREATE INDEX IF NOT EXISTS signal_facets_time_idx
    ON signal_facets (signal_type, key, value_time, tenant_id) WHERE value_time IS NOT NULL;

-- What each signal is about: a package, product or image, with the affected
-- ranges and versions as the provider sent them. Ecosystems check ranges in Go.
-- Symbols name the vulnerable functions, types or packages within the subject,
-- or are NULL when the provider doesn't name any.
CREATE TABLE IF NOT EXISTS signal_subjects (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    signal_id BIGINT NOT NULL REFERENCES signals(id) ON DELETE CASCADE,
    ordinal INTEGER NOT NULL,
    ecosystem TEXT NOT NULL,
    subject_key TEXT NOT NULL,
    affected JSONB NOT NULL,
    symbols TEXT[],
    PRIMARY KEY (signal_id, ordinal, tenant_id)
);

ALTER TABLE signal_subjects ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON signal_subjects;
CREATE POLICY tenant_isolation_policy ON signal_subjects AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- Pages through a subject's signals in order. Records that list a package
-- once per release share a signal_id, which deduplicates.
CREATE INDEX IF NOT EXISTS signal_subjects_key_idx ON signal_subjects (ecosystem, subject_key, tenant_id, signal_id);

-- The distinct lowercased words of each signal's title, for text search. Row
-- level security keeps Postgres from using an index for conditions that
-- aren't leakproof, such as ILIKE, so text search compares whole terms, and
-- ranges of terms for prefixes. The C collation orders terms by bytes, which
-- makes a prefix one range. Each row carries its signal's generation, so a
-- search reads a word's newest signals first.
CREATE TABLE IF NOT EXISTS signal_terms (
    tenant_id INTEGER NOT NULL DEFAULT current_setting('app.current_tenant')::integer,
    signal_id BIGINT NOT NULL REFERENCES signals(id) ON DELETE CASCADE,
    term TEXT COLLATE "C" NOT NULL,
    generation BIGINT NOT NULL,
    PRIMARY KEY (signal_id, term, tenant_id)
);

ALTER TABLE signal_terms ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS tenant_isolation_policy ON signal_terms;
CREATE POLICY tenant_isolation_policy ON signal_terms AS PERMISSIVE FOR ALL TO PUBLIC
    USING (tenant_id = (SELECT current_setting('app.current_tenant')::integer AS current_tenant));

-- Finds a term's signals, newest first. It leaves out signal_id, so the rows
-- of a term that share a generation deduplicate into one index entry. The
-- primary key checks whether a given signal has the other words of a query.
CREATE INDEX IF NOT EXISTS signal_terms_term_idx ON signal_terms (term, tenant_id, generation);
