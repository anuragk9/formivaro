# Release 5.1 — Catalogue stars and full starter exercise demo coverage

Apply from a clean committed Release 5 working tree. Run installer with `--check`, review Flutter replacements, then `--apply`. Restart the backend before launching the updated client. No schema migration, API keys or dependencies. Version remains 0.8.0.

## Favourites
`GET /api/v1/me/nutrition/favorite-sources` returns `[{foodId: UUID, fdcId: integer|null, indianId: string|null}]` for the verified adult owner's external favourites only. Existing `/favorites` and `/favorite-foods` contracts are unchanged. The exact USDA FDC ID or versioned Indian record ID identifies the star, not the display name. A new external star imports the reference record idempotently, then PUTs the personal favourite; removing a star DELETEs that favourite without another import. No diary writes occur. The imported personal food remains after unstar. Import and favourite are separate requests: if the second request fails, the personal food can remain saved without being favourited; refresh and retry. The source mapping is refreshed on search, paging, and switching modes. If mutation status is uncertain, stars are marked unknown until refreshed. Simultaneous edits on another device are reflected on refresh, not pushed live. USDA label retrieval can fail for unsupported foods or provider outages.

## Exercise demonstrations
All 16 built-in Release 5 catalogue IDs have original schematic movement paths, including the 12 previously missing. The same demo dialog is used by the workout library, plan and guide. Play/pause, theme colors and reduced-motion static starting poses remain supported. These are simple 2D illustrations, not anatomically validated or trainer-reviewed exercise videos. Alternate-side exercises show one illustrative side; follow the written instructions. Future exercise IDs require their own illustrations rather than reusing unrelated motions.

## Verify
Run `mvn -B clean test` with Docker, restart backend (`bash scripts/start-backend.sh`), then `dart format lib test`, `flutter analyze`, `flutter test`. Check Indian and USDA stars in the food picker, favourites after closing and reopening or relaunch, unstar from source, no diary entry from star, and all 16 play/pause demos. Verify dark/light and reduced motion. Test on actual app; no Flutter SDK is present in artifact-generation environment.
