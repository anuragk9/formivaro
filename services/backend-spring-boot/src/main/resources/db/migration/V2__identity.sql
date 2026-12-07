CREATE SCHEMA identity;
CREATE TABLE identity.user_account (
    id uuid PRIMARY KEY,
    status text NOT NULL CHECK (status IN ('ACTIVE','LOCKED','DELETING','DELETED')),
    adult_verified_at timestamptz,
    time_zone text NOT NULL DEFAULT 'UTC',
    locale text NOT NULL DEFAULT 'en',
    display_name text,
    deletion_started_at timestamptz,
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    version bigint NOT NULL DEFAULT 0 CHECK (version >= 0)
);
CREATE TABLE identity.identity_subject (
    id uuid PRIMARY KEY,
    user_id uuid NOT NULL REFERENCES identity.user_account(id),
    issuer text NOT NULL CHECK (length(issuer) BETWEEN 1 AND 2048),
    subject text NOT NULL CHECK (length(subject) BETWEEN 1 AND 255),
    created_at timestamptz NOT NULL DEFAULT now(),
    UNIQUE (issuer, subject)
);
CREATE INDEX identity_subject_user_idx ON identity.identity_subject(user_id);
UPDATE foundation.release_info SET version = '0.2.0' WHERE id = 1;
