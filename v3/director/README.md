# Expedition progress

The v3 director stores progress in `user://settings_progress.cfg` beside the
existing GameSettings preferences. An `EDD_SETTINGS_PATH` override puts the
progress file beside the corresponding test or capture settings.

The `[expedition]` section has version `1`, the unlocked act and the last
entered act as separate zero-based indices, a completion flag, and the measured
deflection in arcseconds when present. Continue reopens the last entered scene
from its beginning. Begin Expedition starts a fresh journey.

For a save without a last entered act, an act unlock, a reading, or a
completion flag makes Continue available. Continue opens the furthest
unlocked act. Reaching the title leaves the save file as recorded.
