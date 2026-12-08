ALTER TABLE nutrition.food ADD COLUMN indian_id text;
ALTER TABLE nutrition.food DROP CONSTRAINT nutrition_food_source_check;
ALTER TABLE nutrition.food ADD CONSTRAINT nutrition_food_source_check CHECK (
    (source = 'USER_PROVIDED' AND fdc_id IS NULL AND indian_id IS NULL) OR
    (source = 'USDA_FDC' AND fdc_id IS NOT NULL AND fdc_id > 0 AND indian_id IS NULL) OR
    (source = 'KATORI_INDIAN' AND fdc_id IS NULL AND indian_id IS NOT NULL AND length(indian_id) BETWEEN 1 AND 120)
);
CREATE UNIQUE INDEX nutrition_food_indian_unique ON nutrition.food(user_id, indian_id) WHERE indian_id IS NOT NULL;
UPDATE foundation.release_info SET version='0.5.0' WHERE id=1;
