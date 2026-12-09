-- Persist provider attempts across application restarts and instances.
CREATE TABLE nutrition.photo_quota_global (
    quota_date date PRIMARY KEY,
    attempts integer NOT NULL CHECK(attempts BETWEEN 1 AND 10000)
);
CREATE TABLE nutrition.photo_quota_user (
    user_id uuid NOT NULL REFERENCES identity.user_account(id) ON DELETE CASCADE,
    quota_date date NOT NULL,
    attempts integer NOT NULL CHECK(attempts BETWEEN 1 AND 10000),
    PRIMARY KEY(user_id,quota_date)
);
CREATE INDEX photo_quota_user_day_idx ON nutrition.photo_quota_user(quota_date);
UPDATE foundation.release_info SET version='0.9.1' WHERE id=1;
