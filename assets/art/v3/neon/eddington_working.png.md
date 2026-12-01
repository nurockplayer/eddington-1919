# Provenance for `eddington_working.png`

Edited image-to-image from Neon #764 eddington_working.png per edd-art F1–F4 (board v3-figures-neon-20261201)

- Model `gpt-image-2.6-sunburst` via `openai-image edit`, 1024 × 1536, `xhigh` quality, transparent background.
- Generated 2026-12-01 10:21:05 JST.
- Selection attempt 2. API spend for this edit US$0.096275.
- Image 1 (edit input) `assets/art/v3/neon/eddington_working.png` from Neon #764 (`079928fd`).
- Image 2 (reference) `assets/art/stages/principe_camp.jpg` from `origin/v3/sundy` (`6f183762`), crop `(426, 348, 660, 613)` resized 2× with Lanczos to `principe_camp_posts_drive_2x.png`.
- Image 3 (reference) `assets/art/plates/sundy_arrival.jpg` from `origin/v3/sundy` (`6f183762`).
- Image 4 (identity reference) `assets/art/v3/neon/eddington_looking_up.png` (accepted Step 1b set, `e6820dfd`).
- Post-processing removed alpha values below 8/255, cropped to the remaining alpha bounds, resized to the original 608 px artwork height with Lanczos, and added 4 px of transparent padding. The API alpha was retained for enclosed openings. The cutout was checked on cream and solid navy.

## Verbatim prompt

```text
Keep the exact face, hair, expression, hat or headscarf and clothing from image 1, including their shapes and tonal values. Treat the face as protected. Preserve the distinctive period clothing and dignified expression. Image 4 is the accepted looking-up sprite of the same Eddington. Use it to match the identity, wire spectacles, dark three-piece suit and tapered engraved hand while preserving the specific pose and face angle of image 1. The first pass made the suit too light and warm, particularly across the lapels, jacket body, bent sleeve and thigh. Match their exact near-black, neutral black-brown luminance from image 1 and the accepted suit in image 4. Use dense, clearly spaced and directionally consistent tapered cross-hatching in ink, leaving fine slits of warm paper. Garment shadows retain a low average brightness and black-brown shadow crevices. Keep folds fine, subdued and in their original placement. Make a restrained copperplate engraving edit to image 1, the complete Neon sprite. Preserve its exact pose, proportions, gaze, gesture, clothing folds, props and silhouette. Match the original region by region in lightness, contrast and warm sepia color. It must have the same dark and light shapes at 270 pixels tall. Image 2 shows the engraving of the shadowed camp posts and clockwork box, and image 3 is a secondary period style reference. Use opaque black-brown ink in legible, long, continuous, directional tapered parallel strokes like the engraved strokes on the wooden posts, crossed by a second tapered family in the shadows. Retain more ink than paper in the deepest shadows. Give the smallest marks visible length and direction at a 600-pixel full-sprite scale. Absolutely no grain, stipple, fabric texture, fabric weave, dots, halftone, speckling, wash, airbrush or noise. Thin and taper the contour, with brief breaks along lit edges. Keep lit clothing as warm paper, with sparse open hatching in the folds only. Show the complete original figure and props with margin. Use genuine transparency outside and through all enclosed negative spaces between arms, body and props. No scenery, ground shadow, framing, halos, or extras.
```
