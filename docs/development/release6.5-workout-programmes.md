# Release 6.5: workout programmes and strength history

60 catalogue IDs, preserving the original 36. All have muscle maps; 36 retain schematic motion, 24 new entries have written instructions and optional licensed GIF playback. No licensed media is bundled. Review every demonstration and exercise with a trainer before release. For media setup see release6.4-gym-catalogue.md; use approved commercial redistribution rights and attribution. Do not scrape videos or use premium samples without permission.

GET /api/v1/me/workout/plan optionally accepts split=FULL_BODY, UPPER_LOWER or PUSH_PULL_LEGS. Existing calls default to FULL_BODY. Choice is temporary in the Workout tab, not saved to account. Non-beginners in gym with 30+ minutes and at least two nonadjacent eligible strength days may select Upper/Lower; three are required for PPL. Upper/Lower schedules two strength days; PPL three. The server falls back to Full Body for unsuitable preferences. Mobility remains recovery-only. The programmes are conservative starter templates, not coach-validated; no automatic weight increases. No migration. Existing history is preserved.

Progress groups sets by stable ID in selected 7/30 day window; latest logged set lookup uses 30 days. Records are period-specific, not lifetime PRs; machine loads cannot be compared across equipment. Set logging and UUID retries remain unchanged. No notifications, nutrition or native platform files changed.

Run Maven and Flutter tests. Review all replacements against local customisations; legacy Release 5 test should retain containsAll assertion from previous fix. The 6.4 test now checks all 60 muscle maps and 36 existing movement registrations.
