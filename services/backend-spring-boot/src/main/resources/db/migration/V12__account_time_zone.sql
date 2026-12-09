-- Existing account preferences and historical dates are intentionally unchanged.
ALTER TABLE identity.user_account ALTER COLUMN time_zone SET DEFAULT 'Asia/Kolkata';
UPDATE foundation.release_info SET version='0.9.2' WHERE id=1;
