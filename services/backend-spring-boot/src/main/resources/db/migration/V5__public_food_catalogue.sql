ALTER TABLE nutrition.food ADD COLUMN source text NOT NULL DEFAULT 'USER_PROVIDED';
ALTER TABLE nutrition.food ADD COLUMN fdc_id bigint;
ALTER TABLE nutrition.food ADD CONSTRAINT nutrition_food_source_check CHECK (
    (source = 'USER_PROVIDED' AND fdc_id IS NULL) OR
    (source = 'USDA_FDC' AND fdc_id IS NOT NULL AND fdc_id > 0)
);
CREATE UNIQUE INDEX nutrition_food_fdc_unique ON nutrition.food(user_id, fdc_id) WHERE fdc_id IS NOT NULL;
UPDATE foundation.release_info SET version='0.4.0' WHERE id=1;
