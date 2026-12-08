CREATE SCHEMA wellness;
CREATE TABLE wellness.daily_log (
    user_id uuid NOT NULL REFERENCES identity.user_account(id) ON DELETE CASCADE,
    log_date date NOT NULL,
    water_ml integer CHECK (water_ml BETWEEN 0 AND 15000),
    weight_kg numeric(6,2) CHECK (weight_kg BETWEEN 20 AND 500),
    version bigint NOT NULL DEFAULT 0 CHECK (version >= 0),
    updated_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY(user_id,log_date)
);
UPDATE foundation.release_info SET version='0.7.0' WHERE id=1;
