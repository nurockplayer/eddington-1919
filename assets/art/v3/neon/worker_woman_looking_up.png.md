# Provenance for `worker_woman_looking_up.png`

Edited image-to-image from Neon #764 worker_woman_looking_up.png per edd-art F1–F4 (board v3-figures-neon-20261201)

- Model `gpt-image-2.6-sunburst` via `openai-image edit`, 1024 × 1536, `xhigh` quality, transparent background.
- Generated 2026-12-01 10:24:06 JST.
- Selection attempt 2. API spend for this edit US$0.096878.
- Image 1 (edit input) `assets/art/v3/neon/worker_woman_looking_up.png` from Neon #764 (`079928fd`).
- Image 2 (reference) `assets/art/stages/principe_camp.jpg` from `origin/v3/sundy` (`6f183762`), crop `(426, 348, 660, 613)` resized 2× with Lanczos to `principe_camp_posts_drive_2x.png`.
- Image 3 (reference) `assets/art/plates/sundy_arrival.jpg` from `origin/v3/sundy` (`6f183762`).
- Image 4 (identity reference) `assets/art/v3/neon/worker_woman_working.png` (accepted Step 1b set, `e6820dfd`).
- Post-processing removed alpha values below 8/255, cropped to the remaining alpha bounds, resized to the original 584 px artwork height with Lanczos, and added 4 px of transparent padding. The API alpha was retained for enclosed openings. The cutout was checked on cream and solid navy.

## Verbatim prompt

```text
Keep the exact face, hair, expression, hat or headscarf and clothing from image 1, including their shapes and tonal values. Treat the face as protected. Preserve the distinctive period clothing and dignified expression. Image 4 is the accepted working sprite of the same woman. Use it for the printmaking hand and to preserve her facial identity, headscarf and apron across poses. Keep the light paper apron and dark underlying clothing where they appear in image 1. The first pass slimmed her face and softened the headscarf folds. Preserve her original cheek and jaw width, original nose and eye shapes, expression, and the exact tied headscarf shape and folds from image 1. Keep the underskirt as dark as image 1 and the apron as light paper. Make a restrained copperplate engraving edit to image 1, the complete Neon sprite. Preserve its exact pose, proportions, gaze, gesture, clothing folds, props and silhouette. Match the original region by region in lightness, contrast and warm sepia color. It must have the same dark and light shapes at 270 pixels tall. Image 2 shows the engraving of the shadowed camp posts and clockwork box, and image 3 is a secondary period style reference. Use opaque black-brown ink in legible, long, continuous, directional tapered parallel strokes like the engraved strokes on the wooden posts, crossed by a second tapered family in the shadows. Retain more ink than paper in the deepest shadows. Give the smallest marks visible length and direction at a 600-pixel full-sprite scale. Absolutely no grain, stipple, fabric texture, fabric weave, dots, halftone, speckling, wash, airbrush or noise. Thin and taper the contour, with brief breaks along lit edges. Keep lit clothing as warm paper, with sparse open hatching in the folds only. Show the complete original figure and props with margin. Use genuine transparency outside and through all enclosed negative spaces between arms, body and props. No scenery, ground shadow, framing, halos, or extras.
```
