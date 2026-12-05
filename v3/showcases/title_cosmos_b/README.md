# Beyond the Clouds: 1919 · Contender B

An isolated Forward+ title screen. From the repository root, launch it with
`v3/showcases/title_cosmos_b/play.sh`.

- **1–4** select Meridian, Polar Table, Solar Limb, and Grazing Rays.
- **L** cycles Traditional Chinese, English, Japanese, and Simplified Chinese.
- **Enter** spirals beneath the astrolabe and passes through the corona.
- **Esc** exits the showcase.

`v3/showcases/title_cosmos_b/play.sh --capture-dir /absolute/output/path`
renders all four presets as 1920×1080 PNGs with the default locale and exits.

The historical angular values are displayed in the interface. The visual
deflections and Mercury's precession are exaggerated for legibility.

To regenerate the two GLBs and their embedded 2048×2048 PBR textures, run
`/opt/homebrew/bin/blender --background --python v3/showcases/title_cosmos_b/tools/build_assets.py`
from the repository root.
