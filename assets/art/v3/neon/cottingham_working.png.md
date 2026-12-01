# Provenance for `cottingham_working.png`

Edited image-to-image from Neon #764 cottingham_working.png per edd-art F1–F4 (board v3-figures-neon-20261201)

- Model `gpt-image-2.6-sunburst` via `openai-image edit`, 1024 × 1536, high quality, transparent background.
- Generated 2026-12-01 09:58:41 JST.
- API spend US$0.06643.
- Image 1 (edit input) `assets/art/v3/neon/part_a_sheet.png` from Neon #764 (`079928fd`).
- Image 2 (reference) `assets/art/stages/principe_camp.jpg` from `origin/v3/sundy` (`6f183762`).
- Image 3 (reference) `assets/art/plates/sundy_arrival.jpg` from `origin/v3/sundy` (`6f183762`).
- Post-processing removed alpha values below 8/255, cropped to the remaining alpha bounds, resized to the old 594 px artwork height with Lanczos, and added 4 px of transparent padding. The API alpha was retained for the enclosed openings. The cutout was checked on cream and solid navy.

## Verbatim prompt

```text
Redraw only Edwin Cottingham working, the third man from the left of image 1, as one game sprite. Keep his sturdy build, working angle, dark buttoned waistcoat, rolled shirt sleeves, trousers and boots. Make him a plausible 50-year-old British clockmaker in 1919, with a mature face, a receding hairline, light creases and a neatly trimmed moustache. At waist height he is adjusting the compact brass clockwork drive box of the coelostat. One hand turns the winding key on the box and the other steadies it. The visible box has the rectangular case, projecting key and small hanging weight shown on the side of the masonry pier just below the round tilted mirror in image 2. Include the drive box and weight beside him, with both hands clearly engaging the drive. Use images 2 and 3 for the printed hand and image 2 for the drive design. Leave out the pier, shelter, mirror, telescope and all other figures. Render in the fine 1919 copperplate engraving hand of the two reference plates. Use black-brown ink on warm ivory paper. Build form and fabric tone with closely spaced, tapered parallel hatching and cross-hatching that follows the folds and anatomy. Carry hatching through the broad midtones of the clothes and reserve open paper for the true lights. Let the silhouette be made by tapered strokes, with varied pressure and fine, interrupted contour in the lights. Avoid any uniform dark perimeter, sticker outline, broad flat cream fill, wash, airbrush, grain or stipple. Deliver a single head-to-toe cutout centered in a portrait canvas with margin around the complete subject and props. Use actual transparency around the figure and through all openings between arms, body and props. No ground lines, scenery, cast shadow, border, label, colored fringe or pale halo.
```
