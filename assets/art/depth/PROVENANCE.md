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
| `cambridge-lamp-receiver.png`, `cambridge-lamp-normal.png` | Crop the lit paper and walnut at plate origin (472, 321), size 461×212. Generate low-amplitude normals from central differences of the lightly smoothed engraving stock and grain. | `cambridge-front-mid.png` (local Pillow derivation) |

The Cambridge rain is an original procedural effect in
`shaders/v2/window_rain.gdshader`.

## Kit in `cambridge-front.png`

REL-05. Generated on 2026-12-01 04:18 JST with `openai-image`, model
`gpt-image-2.6-sunburst`, high quality, 1024×1536, transparent PNG.

Image inputs, in order:

1. [`assets/art/portraits/kit_engraving.jpg`](../portraits/kit_engraving.jpg.md),
   the graded REL-05 portrait, for likeness and costume.
2. Pillow PNG crop of `assets/art/stages/cambridge_study_night.jpg` with
   source box (880, 238, 1344, 768), for desk-side light and engraving.
   The CLI input was
   `/Volumes/KIOXIA/eddington-1919-cache/director/rel05-kit/.study-crop.png`.

### Verbatim prompt

> Create one isolated full-body 1919 game sprite on a genuinely transparent RGBA canvas. The first reference is the project portrait of Kit, a fictional Cambridge student aged about twenty. Match his short wavy swept-back dark hair, clean-shaven face, straight nose, thin round wire spectacles, and his off-white collared shirt, dark tie, charcoal V-neck knit sweater and mid-brown tweed jacket. Add dark brown high-waisted trousers and dark lace-up shoes.
>
> Standing naturally with his weight on one leg, body slightly toward screen left, head turned three-quarters toward screen left. His near arm holds a single slim closed dark brown notebook at waist height against his body, and the other arm hangs naturally at his side. Keep arms close to the torso, both soles fully visible, and the silhouette compact and narrow. Full figure centered from hair to soles, with a little transparent clearance around every edge.
>
> The second reference is a Cambridge study engraving crop, for lighting and mark-making only. Match its dark walnut copperplate engraving, with fine engraved parallel lines and cross-hatching, soft stipple on the face, deep walnut on the screen-right side and restrained ivory-tan engraving on his left cheek and lapel from a dim offscreen lamp at screen left. Keep face and cloth subdued in value. Solid crisp silhouette with engraved marks running to the edges. The only visible content is the young man, his clothes and his closed notebook. No room, furniture, floor, paper, cast shadow, text, framing, rim lighting, or white outline.

### Pillow compositing

Used the figure-free foreground at
`839bee21^:assets/art/depth/cambridge-front.png` as the compositing base.
The prior Cambridge figure was consulted for placement and scale. The
generated RGBA sprite was cropped to its alpha ≥ 32 bounding box
(245, 18, 719, 1526), resized with Lanczos to 136×451, and placed at
(1000, 268) on the original 1376×768 foreground. The resized alpha was
remapped linearly from 28–242 to 0–255 and clamped.

Pillow converted the sprite to luminance. At sprite pixel (x, y) with
luminance g and darkness d = 1 − g/255, the first hatch used
`(y + 0.61*x) % 2.52 < 0.31 + 0.60*d` and the second used
`(y - 0.71*x) % 3.15 < 0.20 + 0.63*d`. The cuts reduced luminance by
`17 + 15*x/135` and 65% of that value respectively, allowing more light on
the lamp side. The result was mapped from ink RGB (18, 16, 13) to warm
highlight RGB (170, 150, 118).

A 169×44 contact-shadow matte at (1030, 704) was composited below the
figure. It uses RGB (24, 18, 12), a soft elliptical opacity envelope
sloping to the right, and a 2.52 px hatch with maximum opacity 56 on
strokes and 23 between strokes. The figure and desk share a parallax plane.

The 1920×1080 comparisons composite
`assets/art/depth/cambridge-back.png`, `cambridge-back-mid.png`,
`cambridge-front-mid.png`, and the old or new `cambridge-front.png` in
that order at native size, then resize with Lanczos. These are static art
composites of the four color layers. The separate glass mask drives rain in
the running scene.
