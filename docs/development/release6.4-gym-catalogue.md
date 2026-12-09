# Expanded gym catalogue and muscle maps

36 stable exercise IDs (16 retained plus 20 added). No migration or endpoint change. Historical set names and dates remain untouched. Gym starter plans use leg press, chest press and lat pulldown; home templates remain as before. If those machines are unavailable, users can log another exercise from the library; guided plan substitution is not implemented. Machine load is the displayed stack/platform load and is not comparable between machines. The optional GIF integration is not a bundled professional library.

Primary targets are red on front/back anatomical-region diagrams; supporting targets orange. Original schematic motion drawings are provided for the full catalogue, but are not coach-reviewed and are not realistic 3D animations. Verify exercise instructions and motion with a qualified trainer before public release. The optional media path is offline, using approved locally bundled GIFs with visible credit. No remote URLs or user data transfer.

## Optional licensed GIF pack

Only use media you own or have permission to redistribute in a commercial app. An example source for research is wger (https://wger.de/en/software/api); verify each asset's license, author, exact exercise match and redistribution obligations. Do not scrape or hotlink unlicensed gym videos. RepDB offers free stills with attribution, but its looping animation tier is paid; see https://github.com/RepDB/exercise-dataset. No provider purchase or asset download is performed by this release.

Create `apps/mobile-flutter/assets/exercise_media/` and place each reviewed GIF as `<exercise-id>.gif`. Create `manifest.json` in the same directory with e.g. `{"lat-pulldown":{"asset":"assets/exercise_media/lat-pulldown.gif","credit":"Actual author / source / license URL / modifications (if applicable)"}}`. Replace placeholder credit with verified attribution. Add `assets/exercise_media/` under `flutter: assets:` in pubspec.yaml (preserve existing entries), then `flutter pub get`. The player loads the manifest from the app bundle; when Play is pressed it shows the approved GIF, and Pause returns to the built-in sketch rather than freezing the GIF frame. Reduced motion retains the static sketch and muscle map. Without the manifest or asset it uses the built-in sketch; no network access. Include full licence notices with any redistributed assets.

## Validation

Run Maven tests and Flutter analyze/test. Check equipment load logging, muscle colours in both themes, all existing 16 IDs and all new IDs, home/gym schedules, and optional licensed GIF fallback on a physical device. No change to notifications, time zones, health integration, authentication or nutrition.
