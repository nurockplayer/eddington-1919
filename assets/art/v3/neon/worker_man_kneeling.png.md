# Provenance: `worker_man_kneeling.png`

- **Asset**: `assets/art/v3/neon/worker_man_kneeling.png` (381×591 RGBA PNG, native scale)
- **Subject**: Roça Sundy worker 3 (bareheaded man, rolled sleeves) kneeling while looking up
- **Part**: Part B (consistency — kneeling looking up)
- **Parent sheet**: `assets/art/v3/neon/part_b3_kneeling.png` (see [`part_b3_kneeling.png.md`](part_b3_kneeling.png.md) for full multi-pass history if applicable)
- **Account / Plan**: Owner's Google AI Pro plan (Antigravity `image-generator` subagent, `generate_image` tool; planner `gemini-4-hydrogen-tiered-high`)
- **Date (JST)**: 2026-12-01 02:15:07 JST (cutout verified 2026-12-01 08:56 JST)
- **Blindness compliance**: Zero Codex figure assets were opened or referenced.
- **References used**:
- `assets/art/v3/neon/part_a_sheet.png (own Part A sheet only)`
- **Post-processing**: Extracted at 100% native pixel scale from `part_b3_kneeling.png` via whole-sheet exterior background flood-fill (`dist < 24` from corner median ivory paper RGB) + 2D connected-component isolation + 1 px outer-rim alpha color-unmixing de-halo toward sepia ink (zero resizing, 4 px transparent padding). Visually inspected on a dark Prussian-indigo checkerboard backdrop.

## Verbatim Prompt (Final Generation Pass)

```text
Edit the first image (the 3 kneeling figures pose sheet) while maintaining strict fidelity to the copperplate engraving style, faces, clothing, ink color (#261B15), and completely flat solid warm cream background (#FAF1DF) of the second reference image.

Keep the exact composition, identities, faces, clothing, upward gazes, and poses of all three kneeling figures from the first image, and make ONLY these precise corrections:
1. REMOVE ALL horizontal ground-shadow hatching lines and marks on the floor beneath all three figures' boots, shoes, and knees. Just like the second reference image, the area beneath and around every boot, shoe, and knee must be 100% pure, blank, solid uniform cream (#FAF1DF) with zero floor lines or shadows.
2. Fix the center woman's feet for natural anatomy (only two feet, never three): remove the two extra shoe toes poking out beneath the front/bottom edge of her dark pleated underskirt so the pleated skirt hem drapes cleanly onto the invisible baseline, with her kneeling legs/shoes tucked naturally behind her beneath her skirt (keeping the single visible shoe/foot behind her knees, or two shoes side-by-side behind her).
3. Slightly scale down all three figures together by about 8% toward the bottom baseline so each kneeling figure occupies roughly 62%–68% of the image height, matching the exact native head/torso scale of the standing figures in the second reference image, with generous empty solid cream space above their heads and between the figures.

No borders, no text, no labels, no gradients, no ground shadows anywhere.
```
