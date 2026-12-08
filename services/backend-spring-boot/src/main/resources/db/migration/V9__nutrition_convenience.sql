CREATE TABLE nutrition.favorite_food (
    user_id uuid NOT NULL,
    food_id uuid NOT NULL,
    PRIMARY KEY(user_id, food_id),
    FOREIGN KEY(user_id, food_id) REFERENCES nutrition.food(user_id,id) ON DELETE CASCADE
);
CREATE TABLE nutrition.personal_goal (
    user_id uuid PRIMARY KEY REFERENCES identity.user_account(id) ON DELETE CASCADE,
    kcal integer CHECK(kcal BETWEEN 1 AND 10000),
    version bigint NOT NULL DEFAULT 0 CHECK(version >= 0)
);
UPDATE foundation.release_info SET version='0.8.0' WHERE id=1;
