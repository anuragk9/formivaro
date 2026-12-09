CREATE TABLE nutrition.meal_template (
    user_id uuid NOT NULL REFERENCES identity.user_account(id) ON DELETE CASCADE,
    id uuid NOT NULL,
    name text CHECK (name IS NULL OR length(btrim(name)) BETWEEN 1 AND 80),
    created_at timestamptz NOT NULL DEFAULT now(),
    PRIMARY KEY(user_id,id)
);
CREATE TABLE nutrition.meal_template_item (
    user_id uuid NOT NULL,
    template_id uuid NOT NULL,
    position integer NOT NULL CHECK(position BETWEEN 0 AND 19),
    food_id uuid NOT NULL,
    grams numeric(8,3) NOT NULL CHECK(grams > 0 AND grams <= 5000),
    PRIMARY KEY(user_id,template_id,position),
    FOREIGN KEY(user_id,template_id) REFERENCES nutrition.meal_template(user_id,id) ON DELETE CASCADE,
    FOREIGN KEY(user_id,food_id) REFERENCES nutrition.food(user_id,id)
);
UPDATE foundation.release_info SET version='0.9.0' WHERE id=1;
