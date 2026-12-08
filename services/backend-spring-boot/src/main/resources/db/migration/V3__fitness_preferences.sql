CREATE TABLE identity.fitness_preferences (
    user_id uuid PRIMARY KEY REFERENCES identity.user_account(id) ON DELETE CASCADE,
    goal text NOT NULL CHECK (goal IN ('General fitness','Build strength','Improve endurance','Mobility','Build muscle')),
    experience text NOT NULL CHECK (experience IN ('Beginner','Intermediate','Advanced')),
    equipment text NOT NULL CHECK (equipment IN ('Home / no equipment','Home / equipment','Gym')),
    workout_days integer NOT NULL CHECK (workout_days BETWEEN 1 AND 127),
    duration_minutes integer NOT NULL CHECK (duration_minutes BETWEEN 15 AND 90 AND duration_minutes % 15 = 0),
    adult_attested_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now()
);
-- This records self-attestation only; never changes adult_verified_at.
