# Expedition progress

The v3 director stores progress in `user://settings_progress.cfg` beside the
existing GameSettings preferences. An `EDD_SETTINGS_PATH` override puts the
progress file beside the corresponding test or capture settings.

The `[expedition]` section has version `1`, the unlocked act and the last
entered act as separate zero-based indices, a completion flag, and the measured
deflection in arcseconds when present. Continue reopens the last entered scene
from its beginning. Begin Expedition starts a fresh journey.

Unversioned progress keeps its unlocked acts and reading. A completed legacy
journey can resume at the final act. For other legacy progress, Select Act
provides access to unlocked scenes until the director records an entry.
