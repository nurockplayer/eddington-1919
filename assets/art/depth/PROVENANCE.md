# Engraving depth plates

The cut plates are hand-authored from the game's existing engravings. Pillow
rasterizes the traced outlines at twice the source resolution. OpenCV separates
the dark title fronds and reflects nearby paper and ink under each cut. The
filled bands cover the reveal at full pointer travel.

| Assets | Art prompt | Source |
| --- | --- | --- |
| `title-back.png`, `title-back-mid.png` | Keep the eclipsed sky and distant treeline on separate plates. Extend the sky behind the landscape, palms, and hut. | `../plates/title_totality.jpg` |
| `title-front-mid.png`, `title-front.png` | Cut the observing hut, telescope, and figures together. On the nearest plate keep the framing palms and grass. | `../plates/title_totality.jpg` |
| `title-corona.png` | Isolate the bright engraved streamers in a warm transparent pass, clear of the lunar disc. | Original procedural alpha mask traced from the light in `../plates/title_totality.jpg` |
| `title-haze.png` | Paint a thin drifting bank of dark diagonal hatching in the open sky. | Original procedural mask made with Pillow and NumPy |
| `cambridge-back.png`, `cambridge-back-mid.png`, `cambridge-glass.png` | Separate the window glass from the rear wall, drawers, and clock. Preserve the grain behind the pane edges and mask the glass for rain. | `../stages/cambridge_study_night.jpg` |
| `cambridge-front-mid.png`, `cambridge-front.png` | Cut the lit glass table and lamp as one plane. Keep the writing desk, chair, and gramophone in the foreground. | `../stages/cambridge_study_night.jpg` |

The Cambridge rain is an original procedural effect in
`shaders/v2/window_rain.gdshader`.
