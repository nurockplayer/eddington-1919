# Sundy HD far landscape

OpenAI ImageGen (built-in), 2026-12-01 JST.

Reference: [`sundy_panorama.png`](https://github.com/nurockplayer/eddington-1919/blob/311723818f7edda51bb515b33c1fc7b2160c7e21/assets/art/v3/sundy_panorama.png) at 1500 px wide, plus a study of its crop `(350,245)–(1140,842)` in batch‑1 pixels.

## Style tile prompt (study)

> Edit this copperplate landscape crop as an inpainting tile for a 1919 Roça Sundy game background. Remove the entire thatched observing shelter, posts, coelostat, telescope, trestles, crates and all their reflections. Continue the existing straight sea horizon through the openings at exactly y=40% of image height on the left and through the center. Continue low distant tree-covered hills entering the right, the low rows of coffee trees beneath the sea, and the open sandy clearing with fine rain puddle hatchwork right to the bottom. Keep the crop, viewpoint, edge alignments and visual scale of the exact source. The sky is absolutely blank pale warm ivory paper. This is a native high detail narrow-stroke copperplate engraving, with sharp tapered black-brown strokes, directional parallel hatching and stippling, all tone from the density of fine lines with individually legible strands. Match the source paper and ink closely. No airbrush, wash, blur, frame, text, or people.

## Production prompt

> Edit the ultrawide copperplate reference into a clean background plate for the 1919 Roça Sundy eclipse camp. Use the exact same viewpoint and 2.22:1 canvas. Remove every near object (the large palms and banana leaves framing the sides) and every camp object (thatched shelter with its posts, telescope, mirror, stands and crates), including their reflections. Fill the areas revealed behind them with continuous engraved landscape. Keep existing landscape geometry, most importantly the uninterrupted horizontal sea edge near 57.5% height at left and center, the hillside silhouette at right and the existing plantation house in place at roughly 78% frame width and 58% height. Extend the right hillside into the right edge behind the removed palm at the same height. Rebuild an open clearing with puddle hatches all the way to both lower corners and bottom edge. Maintain exactly flat pale warm ivory sky above seascape and hills (absolutely no clouds/sun/marks). Detailed sharp tapered black-brown copperplate strokes on warm paper. Tone exclusively by directional hatching and stippling. No figures, airbrush, frames, borders, lettering, or wash.

## Post-processing

Tested the engraving hand on the central tile first. For production, used the complete foliage- and camp-free edit as one continuous plate. Registered the edit to the 1869 × 842 frame and shifted it up one native pixel at the sea line. Matched its paper color, ran [FSRCNN ×2 weights](https://github.com/Saafke/FSRCNN_Tensorflow/blob/master/models/FSRCNN_x2.pb), run locally through OpenCV `dnn_superres` 4.14.0. Traced the alpha skyline from the engraved edge and left the sky clear. Exported registered 3738 × 1684 RGBA.
