# Engraving depth maps

Both maps are original, hand-traced masks made with Pillow from the project's
existing plates. Red holds four depths with smooth transitions across the
engraving. Green holds the Cambridge window glass mask.

| Asset | Prompt | Source |
| --- | --- | --- |
| `title_depth.png` | Trace the eclipsed sky, the distant treeline, the observing hut and figures, and the framing palms and grass at four depths. | `../plates/title_totality.jpg`. Hand-traced polygons at 900 × 506 px with an 11 px Gaussian transition. |
| `cambridge_depth.png` | Trace the windows, the wall with the drawers and clock, the lightbox and lamp, and the gramophone and writing desk at four depths. Mask the uncovered glass panes for rain. | `../stages/cambridge_study_night.jpg`. Hand-traced polygons at 900 × 506 px with a 9 px depth transition and a 1.3 px glass transition. |

The corona shimmer, moving hatched cloud, and rain streaks are original
procedural effects authored in `shaders/v2/engraving_depth.gdshader`.
