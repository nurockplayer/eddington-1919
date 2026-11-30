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

## Kit in `cambridge-front.png`

Project-created art, generated with Codex ImageGen from
`../portraits/kit_engraving.jpg` (identity and costume) and a crop of
`../stages/cambridge_study_night.jpg` (desk, linework and light).
Both studies were composited into a study preview. The left figure with the
notebook was selected for the clear profile and compact silhouette. Pillow
trimmed the alpha matte, mapped the ink and paper values to warm brown and
muted tan. The figure is baked into the existing writing desk and chair plate
so they share parallax.

The art review pass keeps the selected pose and its placement. A procedural
Pillow pass cuts variable-width strokes at 2.52 and 3.15 source-pixel spacing,
with thicker cross-hatching in the dark fabric and more light on the lamp
side. A second hatch mask anchors both soles and trails right across the
floorboards, away from the lamp.

> Create a small two-study game sprite audition on a single truly transparent RGBA canvas, 2 columns with broad gap, two separate full-height standing poses of the SAME individual, from head to soles, no overlap. Reference kit.png is the actual project portrait: faithfully match this young man, round thin wire spectacles, wave of short swept-back dark hair with side part, straight nose and clean-shaven face, collared off-white shirt, dark tie, charcoal V-neck knit sweater and mid-brown herringbone wool three-button jacket, dark brown high-waisted trousers, dark lace-up shoes, c. 1919. Study A on the left: poised naturally, weight on one leg, arms close to body, holding a slim closed brown notebook at waist height. Study B on the right: same person and outfit, body slightly toward screen left and head turned toward screen left, one hand resting over the other at waist height. Heads turned three-quarter toward left like the portrait, finely delineated. The desk reference gives the actual style and illumination. Late-night copperplate intaglio book engraving, fine parallel hatched burin lines with visible warm dark-brown-black ink, densely engraved cross-hatching in shadows, subtle stipple on face, deep walnut shadows especially on the image-right sides, restrained ivory-tan on his left cheek and lapel lit by one dim desk lamp offscreen left. The figure goes into a dark brown engraving, so keep the cloth and face subdued in value, with lighter thin engraved strokes restricted to left-facing forms. Crisp solid silhouette, interior engraving reaches to its edges, no rim light, no paper fringe, no backing paper, no floor or cast shadow, no room, no labels, no framing, no white outline. Keep shoes completely in frame.
