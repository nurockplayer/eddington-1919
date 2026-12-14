# 16 Plates in the Ruby Glow

Launch with Godot 4.7.2 on your PATH.

```sh
./v3/showcases/act4_darkroom_b/play.sh
```

| Key | Action |
| --- | --- |
| Left, Right, P | Select an exposure on the rack |
| B | Blink between the eclipse and reference fields on the comparator |
| Space | Hold the telegraph key for a dot or dash |
| 1–5 | Cut to the cellar, rack, selected plate, comparator, or telegraph |
| Esc | Close the showcase |

To save all five views as 1920×1080 PNGs, run the launcher with
`--capture-dir /absolute/output/path`.

Rebuild the original GLBs from the repository root with Blender 5.3.

```sh
/opt/homebrew/bin/blender --background --python v3/showcases/act4_darkroom_b/tools/build_assets.py
```

The expedition exposed sixteen plates at Príncipe. Two yielded useful star
positions, giving a combined result of 1.61″ ± 0.30″ (probable error). The
numbered surviving plates, their star patterns, the room, and the telegram
inscription are dramatized. [Astronomy & Geophysics](https://academic.oup.com/astrogeo/article-pdf/50/4/4.12/787513/50-4-4.12.pdf#page=1)
[Historical reanalysis](https://doi.org/10.1098/rsnr.2020.0040)
