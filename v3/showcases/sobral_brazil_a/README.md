# The Sobral eclipse

On 29 May 1919, Andrew Crommelin and Charles Davidson observed the eclipse at the Sobral Jockey Club in Ceará, Brazil. Two rotating coelostats fed sunlight into horizontal instruments. The 4-inch Cortie refractor, with a 19-foot focal length and an 8-inch coelostat, delivered the sharper plates. The large astrograph used a 13-inch objective and a 16-inch coelostat. Heating likely distorted the larger mirror and compromised the focus.

The smaller instrument yielded a solar-limb deflection of **1.98″ ± 0.12″**. **0.93″** was one result inferred from the blurred astrographic plates. The eyepiece shows the difference in image quality on the same composited Hyades field. The numbers describe inferred light deflection.

## Play

Run `./v3/showcases/sobral_brazil_a/play.sh` from the repository root with Godot 4.7 and a Forward+ display.

| Key | View |
| --- | --- |
| 1 | Golden morning in the courtyard |
| 2 | The Cortie refractor under the crescent Sun |
| 3 | Moving shadow bands on the limewashed wall |
| 4 | Totality above the colonnade and both rigs |
| 5 | Low courtyard view from between the instruments |
| Space | Start the 45-second daylight-to-totality sequence |
| V | Open the eyepiece and switch between sharp and astigmatic optics |
| Esc | Return to the courtyard or quit from the courtyard |

## Capture

```sh
./v3/showcases/sobral_brazil_a/play.sh --capture-dir /absolute/path/to/sobral
```

The launcher saves seven 1920 × 1080 PNGs and exits. Frames 01–05 follow the five camera presets. Frames 06–07 show the two eyepiece views.

## Rebuild the original assets

```sh
/opt/homebrew/bin/blender --background --python v3/showcases/sobral_brazil_a/tools/build_assets.py
```

The three GLBs carry baked 2048 × 2048 base color, tangent normal, and packed roughness/metallic atlases. Godot reads the GLBs directly at launch.

The colonnade, equipment finishes, apparent solar size and stellar composition are art direction. The eyepiece is a real-time illustration of the photographic comparison.

Historical sources [Royal Observatory Greenwich expedition and instruments](https://www.royalobservatorygreenwich.org/articles.php?article=1283) · [Royal Society historical analysis and original reductions](https://doi.org/10.1098/rsnr.2020.0040)
