-- Read-only aggregate preview of the optional retention task. No account IDs or meal contents.
BEGIN READ ONLY;
WITH owners AS (
  SELECT id, ((current_timestamp AT TIME ZONE time_zone)::date - interval '1 year')::date AS cutoff
  FROM identity.user_account WHERE status IN ('ACTIVE','LOCKED')
)
SELECT 'nutrition_diary' AS record_type, count(*) AS eligible_for_purge
FROM nutrition.diary_entry d JOIN owners o ON o.id=d.user_id WHERE d.diary_date<=o.cutoff
UNION ALL
SELECT 'workout_sets', count(*) FROM workout.set_log d JOIN owners o ON o.id=d.user_id WHERE d.log_date<=o.cutoff
UNION ALL
SELECT 'wellness_days', count(*) FROM wellness.daily_log d JOIN owners o ON o.id=d.user_id WHERE d.log_date<=o.cutoff;
ROLLBACK;
