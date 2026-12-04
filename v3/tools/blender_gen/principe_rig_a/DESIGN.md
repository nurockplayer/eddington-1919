# Oxford astrograph at Roça Sundy

One Blender unit is one metre. The glass plate centre is 1.18 m above grade at X=0. +X points toward the objective and coelostat, along the inferred ENE bearing. The fixed tube falls toward the mirror by 2°. In Blender +Z is up.

| Assembly | Source fact | Reconstruction dimensions |
| --- | --- | --- |
| Oxford tube and optics | A3.1, two sections of bolted steel, 3.43 m from plate to the 13 in objective. An 8 in stop sits in front. | Shell X=.176–3.402 m, radii .175/.183 m and 6 mm walls. Joint at X=1.80 m. Stop 52 mm ahead of the objective, within a 156 mm hood. |
| Cases and V-blocks | A3.1, wooden V-blocks on packing cases, with lateral adjustment at the breech. | Cases centred at X=.539/2.740 m, .696 m long and .730/.644 m wide, tops at .789/.734 m. V-blocks 202 mm deep with 90° cuts. Rear adjuster bed .365 × .462 m. |
| Plate breech | A3.1, wooden breech, 16 cm square glass, light-tight carrier with opaque slide and three registration screws. | Breech .206 × .332 × .327 m. Carrier body .186 m square, with 28 mm rails and 2.5 mm glass. Blade .174 × .169 m, shown pulled 80 mm sideways. Removable carrier rises in the two vertical guides. |
| Coelostat | A3.1 and A3.3, 16 in flat mirror, fixed stone pier and polar clock drive. A3.3 gives an inferred mirror normal near azimuth 269°, altitude 25°. | Mirror centre X=4.22 m and about 1.03 m high. Glass 15 mm thick. Cell OD .444 m, trunnion bearings ±.256 m along the polar axis. Coping .672 × .716 m, top at .801 m. Wheel radii .120/.043 m, drum radius .039 m. |
| Drive weight and pit | A3.1, weight dropped into a pit and clock ran 36 minutes per winding. | Weight .090 m diameter × .151 m high, centred .325 m above grade. Timber-lined opening about .28 × .23 m, depth .62 m. |
| Exposure screen | A3.1–A3.2, Cottingham exposed the plates with a cardboard screen at the objective. | Handheld paddle about .34 × .33 m × 5 mm, with a .199 m handle. Shown resting on the front case, about .4 m from the objective. |
| Metronome | A3.5, audible timing throughout totality. | Spring metronome .104 × .112 × .217 m with a .145 m working pendulum, set on the rear crate. |

Other inferred fabrication measurements are the flange, seam, rivet, screw, rail, handle, axle, shimming, masonry and gearing details. Their individual numeric dimensions are in the corresponding assembly functions in [generate.py](generate.py). Mount, woodwork and controls use period-informed shapes and scale.

`mirror_cell` turns about its local Z (Godot Y), the polar shaft through the mirror centre. `drive_weight` moves vertically from its own centre. `plate_carrier` lifts along tube-local Z, and its child `dark_slide` draws toward −Y. `exposure_screen` is a free paddle with its origin at the grip. `metronome_arm` turns about X at the arbor.

Historical sources are the expedition report [§§5, 8, 27–30](https://w.astro.berkeley.edu/~kalas/labs/documents/dyson1920.pdf), [Eddington's account](https://en.wikisource.org/wiki/Page:Eddington_A._Space_Time_and_Gravitation._1920.djvu/130), and [Soares on Cottingham](https://doi.org/10.1098/rsnr.2025.0055), as collated in the lead's Príncipe facts A3.1–A3.5.

## Regenerate

From the repository root, use the command below. For a Cycles CPU preview, replace the last argument with an absolute path ending in `wide.png`, `plate-end.png` or `mirror.png`.

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup \
  --python v3/tools/blender_gen/principe_rig_a/generate.py -- v3/assets/models/principe_rig_a.glb
```
