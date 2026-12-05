# Cambridge Observatory Dome at Night

This standalone visual showcase stages a winter night in the Cambridge
Observatory during 1915–1919. A brass armillary with a Mercury precession
mechanism and a Berlin envelope frame the contrast between Newtonian
clockwork and Einstein's 1915 work. The room and instruments are stylized
Victorian designs.

Run `./v3/showcases/act1_hogwarts_a/play.sh` with Godot 4.7 on your PATH.
The launcher opens the showcase scene with Forward+ and imports the models on
the first run.

| Control | Action |
| --- | --- |
| 1–5 | Grand Cathedral Wide, Brass Orrery Macro, Mezzanine Gallery Overlook, Moonlit Dome Slit Silhouette, Einstein's 1915 Desk |
| Space | Start or stop the cinematic tour |
| R | Run the shutter rack and turn the telescope |
| O | Increase or ease the orrery's spin |
| Drag the orrery | Turn the brass rings by hand |
| Drag elsewhere or right-drag | Orbit the selected view |
| Scroll | Dolly in or out |
| F12 | Save all five 1920 × 1080 views in Pictures/Cambridge Observatory and exit |

To capture directly, run `./v3/showcases/act1_hogwarts_a/play.sh --capture-dir /absolute/output/path`.
The output directory receives five PNGs and an index.

To regenerate the four GLBs, run this command from the repo root.

```sh
/opt/homebrew/bin/blender --background --python v3/showcases/act1_hogwarts_a/tools/build_assets.py
```

The GLBs embed 256 × 256 albedo and normal maps plus a packed linear texture
with ambient occlusion in R, roughness in G, and metallic in B.
