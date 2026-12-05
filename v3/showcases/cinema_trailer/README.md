# Beyond the Clouds: 1919 · Cinema Trailer

Run `./v3/showcases/cinema_trailer/play.sh` from a Godot-imported checkout.
The 60-second director opens in Forward+ and starts immediately. On a fresh
checkout, import the project first with `godot --headless --path . --import`.

| Control | Action |
| --- | --- |
| Space | Pause or resume |
| R | Restart |
| 1–6 | Jump to a shot |
| L | Cycle Traditional Chinese, English, Japanese, and Simplified Chinese |
| B | Toggle the 2.39:1 aperture |

| Trailer time | Stage |
| --- | --- |
| 0–9 s | Cambridge · A letter from Berlin |
| 9–18 s | Atlantic · The crossing |
| 18–31 s | Príncipe · Totality |
| 31–40 s | Roça Sundy · The surviving plates |
| 40–49 s | London · The Royal Society verdict |
| 49–60 s | Beyond the Clouds: 1919 |

## Key art

```sh
./v3/showcases/cinema_trailer/play.sh --capture-dir /absolute/path/to/key-art
```

The windowed launcher writes six 1920×1080 PNGs at fixed frames and exits.
Each capture uses the default Traditional Chinese title and cinema aperture.
Pass an unused directory path. The launcher creates missing parent directories
and rejects an existing output directory. Relative output paths resolve from
the repository root.

## Rebuild the dioramas

```sh
/opt/homebrew/bin/blender --background --python v3/showcases/cinema_trailer/tools/build_assets.py
godot --headless --path . --import
```

The six GLBs embed 2048×2048 albedo and metallic-roughness maps. The generated
walnut roughness is centered at 0.65. All six stage models are loaded before
playback. The ocean, sky, lensing, optical effects and score render live.
