# Príncipe rig, candidate B

Source for A3.1–A3.5: `/Volumes/KIOXIA/eddington-1919-cache/v3-art/epic-facts-v1.md`.
Art reference: `docs/design/ART_V3.md` v22 and the Act 3 totality target.
All measurements below are metres unless marked otherwise. Blender X runs from the plate toward the mirror, Z up. Ground is Z = 0.

| Part | Source fact | Model dimensions and construction inferred for this candidate |
| --- | --- | --- |
| Optics and tube | A3.1: 13 in objective, 8 in stop, 3.43 m optical distance, steel tube bolted from two sections | Plate centre 1.20 above grade. Folded octagonal shells 0.382/0.398 across, 7 mm wall, ends at X = .196, 1.76 and 3.408 along the tilted axis. Flanges 0.434–0.460 across × 20 mm, 5.2 mm seam rivet radius. Crown thickness 18–26 mm, 0.368 cell and stop OD, 0.372 × 0.159 rolled dew cap. |
| Supports | A3.1: wooden V-blocks on packing cases, laterally adjustable at the breech | Supports at .78 and 2.88 along the axis. Case depth × width × wall top .84 × .65 × .818 rear, .77 × .58 × .746 front. 30 mm planks, 74 mm skids, 302 mm deep V-blocks, rear .535-wide transverse rail. |
| Breech and focusing | A3.1: wood breech, three plate registers | Breech .163 deep × .396 across, .365-high brass guides, .180-long carrier channels, guides and focus screws about 0.19 off axis, 60 mm focus wheels, 5.2 mm graduation pitch. |
| Carrier and slide | A3.1: 16 cm square glass, opaque slide withdrawn after inserting carrier | The brief's nominal .160 square also sets the carrier frame envelope. Frame .023 thick, 14 mm rails, 2.8 mm glass; dark blade .143 × .155 × .0035 with an 0.078 m nominal draw and 78 mm bow. Second cover shown seated. |
| Coelostat | A3.1: separate 16 in flat mirror on a stone pier. A3.3: ENE axis, slight downward tube aim, reflecting face about 269° bearing and 25° up | 2° slope, mirror 4.64 from rear datum horizontally (about 1.21 past the objective). 12 mm glass, 0.448 OD cast cell, 0.492 polar bearing spacing. Polar axis at 1.67° to the horizon, inferred from the site latitude. Pier .666 × .654 footprint and .664 cap height. |
| Clock, weight and pit | A3.1: clockwork with a falling weight over a pit, 36 min of run | Visible clock frame .135 × .27 × .25, 38/17/15-tooth gear centres, 88 mm drum, 102 × 174 mm cast weight. Shaft rim about .43 × .40, bottom .59 below grade. The winding crank and fairlead sizes and short mounting details are reconstructions. |
| Exposure screen | A3.1–A3.2: Cottingham handled cardboard at the objective separately from the dark slide | .395 × .405 × .006 in the open pose with a wooden grip and wire bow, about .10 past the dew-cap lip. |
| Timing | A3.5: an audible metronome | A .121 × .126 × .209 open pyramidal case on the breech packing case, with a .17 pendulum, winding key and sliding bob. Shape and placement are inferred. |

Dimensions of unsourced fasteners, edge breaks, clips, trim, and decorative scale marks use the fabrication values in `generate.py`. They are model choices as well.

- `mirror_cell` rotates around local Z in Blender (Y in glTF/Godot), through the polar bearings. The glass has a separate face-aligned mesh.
- `drive_weight` translates vertically from its mass centre; the cord shows the exported pose. `plate_carrier` translates in the slot from the plate centre. Its child `dark_slide` starts half drawn and translates from its grip.
- `exposure_screen` has its origin at the operator's grip. `metronome_arm` rotates around local X at its lower pin.
- Silvered glass reflects scene light. The inspection stage is preview-only. The Act 3 sky and eclipse reflection are scene lighting inputs.

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup --python-exit-code 1 --python v3/tools/blender_gen/principe_rig_b/generate.py -- v3/assets/models/principe_rig_b.glb --previews /path/to/stills
```
