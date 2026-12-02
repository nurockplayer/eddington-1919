# Sundy bird sprite sheet

OpenAI ImageGen (built-in), 2026-12-01 JST.

Reference: [`sundy_panorama.png`](https://github.com/nurockplayer/eddington-1919/blob/311723818f7edda51bb515b33c1fc7b2160c7e21/assets/art/v3/sundy_panorama.png) at 1500 px wide for ink and hatch style.

## Prompt

> Create one transparent sprite sheet for small birds at a 1919 eclipse camp on Príncipe. Five isolated silhouettes of the following sequence in a single left-to-right row with generous blank transparent space between occupied cells, entirely within the sheet. Cells 1 to 4 are the same small starling-like island bird seen in a three-quarter side view flying to the right, torso at the same angle, scale and height in all four: (1) wings lifted high at the top of the upstroke, (2) wings stretched straight outward at mid-stroke, (3) wings swept low on the downstroke, (4) wings partly folded backward recovering into the next upstroke. Cell 5 is a single little perched flock springing upward from one very short thin twig, some still perching and others just taking off. Tiny black-brown copperplate silhouettes, nearly solid but with just a few crisp carved feather lines at larger sizes; readable as silhouettes at game scale. The reference supplies only color and line quality. Flat genuine zero-alpha transparent background everywhere, no paper, ground, labels, text, grids, boxes, frames, washes or shadows. All birds separate from sheet boundaries.

## Post-processing

Kept the generated alpha with slight fringe cleanup. Extracted and resampled all five poses by the same factor, aligned the four flight silhouettes at the beak and centered the flock in its cell. Repacked as five 192 × 192 cells in one RGBA row.
