# RMS Anselm · Atlantic storm

Run `./v3/showcases/act2_storm_b/play.sh` with Godot 4.7.2 on PATH.
The launcher imports the assets and opens the Forward+ showcase.

| Key | View or action |
| --- | --- |
| 1 | Promenade Deck & Storm Sea Wide |
| 2 | Glowing Brass Binnacle Macro |
| 3 | Warm Cabin Window & Rain |
| 4 | Mast & Parting Starry Clouds |
| 5 | Lashing Crates & Atlantic Swell |
| T | Lightning and delayed thunder |
| C | Celestial sextant with the Cambridge–Príncipe latitude scale |
| M | Reduced deck motion |

`./v3/showcases/act2_storm_b/play.sh --capture-dir /absolute/output/path` writes
one 1920×1080 PNG per view and exits. Capture stops before rendering if any of
the five output paths already exists. Relative capture paths resolve from the
project root.

Rebuild the original models and their embedded 2K texture maps from the project
root with Blender 5.3.

```sh
/opt/homebrew/bin/blender --background --python v3/showcases/act2_storm_b/tools/build_assets.py
```
