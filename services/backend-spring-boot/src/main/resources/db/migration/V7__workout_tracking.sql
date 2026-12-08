CREATE SCHEMA workout;
CREATE TABLE workout.set_log (
    user_id uuid NOT NULL REFERENCES identity.user_account(id) ON DELETE CASCADE,
    id uuid NOT NULL,
    exercise_id text NOT NULL CHECK (length(exercise_id) BETWEEN 1 AND 80),
    exercise_name text NOT NULL,
    log_date date NOT NULL,
    reps integer NOT NULL CHECK (reps BETWEEN 1 AND 100),
    weight_kg numeric(6,2) NOT NULL CHECK (weight_kg BETWEEN 0 AND 500),
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY(user_id,id)
);
CREATE INDEX workout_set_day_idx ON workout.set_log(user_id,log_date,created_at,id);
CREATE TABLE workout.deleted_set (
    user_id uuid NOT NULL REFERENCES identity.user_account(id) ON DELETE CASCADE,
    id uuid NOT NULL,
    deleted_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY(user_id,id)
);
UPDATE foundation.release_info SET version='0.6.0' WHERE id=1;
