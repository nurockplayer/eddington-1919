# Provenance: `worker_woman_cheering.png`

- **Asset**: `assets/art/v3/neon/worker_woman_cheering.png` (381×653 RGBA PNG, native scale)
- **Subject**: Roça Sundy worker 2 (woman with headscarf) cheering with arms raised
- **Part**: Part B (consistency — cheering)
- **Parent sheet**: `assets/art/v3/neon/part_b2_cheering.png` (see [`part_b2_cheering.png.md`](part_b2_cheering.png.md) for full multi-pass history if applicable)
- **Account / Plan**: Owner's Google AI Pro plan (Antigravity `image-generator` subagent, `generate_image` tool; planner `gemini-4-hydrogen-tiered-high`)
- **Date (JST)**: 2026-12-01 02:14:25 JST (cutout verified 2026-12-01 08:56 JST)
- **Blindness compliance**: Zero Codex figure assets were opened or referenced.
- **References used**:
- `assets/art/v3/neon/part_a_sheet.png (own Part A sheet only)`
- **Post-processing**: Extracted at 100% native pixel scale from `part_b2_cheering.png` via whole-sheet exterior background flood-fill (`dist < 24` from corner median ivory paper RGB) + 2D connected-component isolation + 1 px outer-rim alpha color-unmixing de-halo toward sepia ink (zero resizing, 4 px transparent padding). Visually inspected on a dark Prussian-indigo checkerboard backdrop.

## Verbatim Prompt (Final Generation Pass)

```text
A 16:9 character pose sheet in the exact same late-Victorian copperplate engraving style as the reference image, rendered solely in crisp black-brown sepia ink (#261B15) fine parallel and cross-hatching line art on a completely flat, solid, uniform warm cream ivory background (#FAF1DF). Zero watercolor wash, zero airbrush gradients, zero ground shadows beneath the feet, zero frame borders, zero text or labels. Single horizontal row of exactly 3 full-body standing figures arranged cleanly from left to right along the same invisible horizontal ground baseline, with generous wide empty cream space separating each figure from the others and from all edges of the frame. Each standing body occupies roughly 70 to 75 percent of the image height, with raised arms and raised hat reaching up to about 85 percent height cleanly inside the frame with ample cream margin above and below so nothing is cropped. These 3 figures must match the exact faces, skin tones rendered in copperplate hatching, hairstyles, proportions, and outfits of the rightmost three figures (positions #5, #6, and #7) in the reference image, shown in authentic, joyful, dignified cheering poses:

1. Left figure (exact same man as position #5 in the reference): The West African man wearing the exact same light-colored open-collar cotton work shirt with sleeves rolled to mid-forearm, light cotton trousers, and dark leather boots. He has taken off his exact wide-brimmed woven straw hat and holds it raised high above his head in one raised hand while cheering joyfully, revealing his short natural hair, with a warm triumphant smile and natural dignified expression.

2. Center figure (exact same woman as position #6 in the reference): The West African woman wearing the exact same tied light headscarf knotted at the back, light-colored cotton blouse with notch neckline and sleeves pushed up to below the elbow, long full cream apron tied at the waist over a darker pleated ankle-length underskirt, and plain flat shoes. She stands facing slightly three-quarter forward with both arms raised joyfully upward and slightly outward in celebration, looking up slightly with a radiant, dignified smile.

3. Right figure (exact same man as position #7 in the reference): The bareheaded West African man with short natural dark hair, wearing the exact same open-collar light cotton work shirt with sleeves rolled to mid-forearm, dark cross-hatched belted work trousers, and leather boots. He stands full-body clapping both hands together happily at chest-to-shoulder height with an open, joyful, dignified smile.
```
