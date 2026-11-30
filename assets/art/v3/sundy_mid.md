# Sundy panorama mid layer

OpenAI ImageGen (built-in), 2026-12-01 JST.

Derived from [`sundy_panorama.png`](sundy_panorama.png).

## References

- `assets/art/stages/principe_camp.jpg` — camp viewpoint, shelter, instruments, paper, and hatchwork.
- `assets/art/plates/sundy_arrival.jpg` — plantation house, paper, and hatchwork.

## Prompt

> Use case: historical-scene. Generate a native-resolution game panorama for a 1919 eclipse observation camp at Roça Sundy on Príncipe, early afternoon after rain. Output an ultrawide 2.22:1 canvas, ideally 3840×1728 or the largest available native size at this aspect. The attached camp and arrival plates are references for perspective, paper color, copperplate linework, shelter, equipment and house. Draw a new wider view from the same standing eye level. Leave the sky as completely plain, flat, unprinted pale warm ivory paper, including all open gaps behind palm fronds, above the sea, and above the hills. No sky marks of any kind: no clouds, hatching, atmospheric wash, sun, moon or horizon glow. Sea horizon at 55 percent of canvas height spans the left third. Place low lush plantation hills to the right and a small low hipped-roof plantation house with a veranda in the middle distance, visible to the right of the shelter, without any lettering. The central clearing has a thatched observing shelter on wood posts, center-left, with a coelostat mirror beside a long horizontal telescope tube on two wooden trestles, and closed wooden photographic plate boxes nearby. Foreground palms and banana leaves frame just the extreme left and right borders, entering directly from the edges, with crisp readable outlines against the empty paper and limited overlap with the instruments. Fine etched puddle reflections in the sandy clearing. Match the reference plates' late-Victorian copperplate hand, black-brown ink on warm ivory paper with fine tapered strokes, directional crosshatching and stippling, warm muted olive implied by the engraved tonal values on hills. All values made by density of engraved strokes. Open paper highlights within the objects. Fill the canvas edge-to-edge at ground level. No vignette, no margins or frame, no lettering, no people, no signatures, no airbrush shading, no gray wash, no grain overlay and no photographic texture.

## Post-processing

Traced a mask for the clearing, thatched shelter, coelostat, telescope, and plate boxes in Pillow. Assigned the visible pixels to their depth layer with NumPy and unmatted the skyline edges against the warm paper. Saved at the source 1869 × 842 in RGBA, with transparent sky and transparent regions outside this layer.
