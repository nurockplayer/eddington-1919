# Bench scene handoff

Open `res://slice3d/scenes/bench.tscn` with `tools/play_slice3d.sh`.
The bench is in metres. Its working surface is at Y = 0, and the seated
viewer faces toward −Z. These attachment transforms are relative to the
bench root unless a parent is specified.

| Run | Marker path | Local transform and mounting surface |
| --- | --- | --- |
| T2 | `Attachments/OpalTray` | Translation (−0.30, 0, 0.17), identity rotation. The centre of the tray footprint is at bench level. |
| T3 | `Attachments/ComparatorBase` | Translation (−0.015, 0, −0.035), identity rotation. The centre of the cast-iron base footprint is at bench level. |
| T3 | `Attachments/ComparatorBase/ShaftAxis` | Translation (0.08, 0.07, 0.125) relative to `ComparatorBase`, identity rotation. The shaft runs along local +X. |
| T5 | `Attachments/LedgerSpread` | Translation (0.38, 0, 0.065), rotation −12° around Y. The spread is centred here with the underside of the cover at bench level and its spine along local Z. |

All markers have unit scale. Mount the prop under its marker and replace the
`Placeholder` child. Keep the shaft marker under the comparator base.

`Rig.move_to(&"Bench")` returns the dolly tween. Other pose names are
`&"Drum"`, `&"Eyepiece"`, and `&"Ledger"`. Their transforms and FOV are
authored under `Rig/Poses`. The rig starts at Bench and owns the single camera
and the 0.6-second focus pull on entry to Eyepiece or Ledger.

The key is authored at 2500 K. The project uses nonphysical light units, so
the spot uses the corresponding warm sRGB approximation (1.0, 0.624, 0.275).
