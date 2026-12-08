CREATE SCHEMA nutrition;

-- Personal, immutable nutrition labels. No fabricated generic reference data.
CREATE TABLE nutrition.food (
    user_id uuid NOT NULL REFERENCES identity.user_account(id) ON DELETE CASCADE,
    id uuid NOT NULL,
    name text NOT NULL CHECK (length(btrim(name)) BETWEEN 1 AND 120),
    kcal_per_100g numeric(8,3) NOT NULL CHECK (kcal_per_100g BETWEEN 0 AND 1000),
    protein_per_100g numeric(6,3) NOT NULL CHECK (protein_per_100g BETWEEN 0 AND 100),
    carbs_per_100g numeric(6,3) NOT NULL CHECK (carbs_per_100g BETWEEN 0 AND 100),
    fat_per_100g numeric(6,3) NOT NULL CHECK (fat_per_100g BETWEEN 0 AND 100),
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, id),
    CHECK (protein_per_100g + carbs_per_100g + fat_per_100g <= 100)
);

CREATE TABLE nutrition.diary_entry (
    user_id uuid NOT NULL REFERENCES identity.user_account(id) ON DELETE CASCADE,
    id uuid NOT NULL,
    food_id uuid NOT NULL,
    diary_date date NOT NULL,
    meal text NOT NULL CHECK (meal IN ('BREAKFAST','LUNCH','DINNER','SNACK')),
    grams numeric(8,3) NOT NULL CHECK (grams > 0 AND grams <= 5000),
    version bigint NOT NULL DEFAULT 0 CHECK (version >= 0),
    created_at timestamptz NOT NULL DEFAULT now(),
    updated_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, id),
    FOREIGN KEY (user_id, food_id) REFERENCES nutrition.food(user_id, id)
);
CREATE INDEX nutrition_diary_day_idx ON nutrition.diary_entry(user_id, diary_date, created_at, id);
CREATE INDEX nutrition_diary_food_idx ON nutrition.diary_entry(user_id, food_id);

-- Deletion leaves only an opaque ID until the retention policy is implemented.
-- This prevents a retried create from recreating an explicitly removed diary entry.
CREATE TABLE nutrition.deleted_entry (
    user_id uuid NOT NULL REFERENCES identity.user_account(id) ON DELETE CASCADE,
    id uuid NOT NULL,
    deleted_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, id)
);
UPDATE foundation.release_info SET version = '0.3.0' WHERE id = 1;
