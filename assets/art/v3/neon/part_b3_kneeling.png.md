# Provenance: `part_b3_kneeling.png`

- **Asset**: `assets/art/v3/neon/part_b3_kneeling.png` (1376×768 RGB PNG)
- **Part**: Part B (consistency — kneeling looking up)
- **Account / Plan**: Owner's Google AI Pro plan (Antigravity `image-generator` subagent, `generate_image` tool; planner `gemini-4-hydrogen-tiered-high`)
- **Date (JST)**: 2026-12-01 02:15:07 JST
- **Blindness compliance**: Zero Codex figure assets (`assets/art/v3/sundy_figure_sheet.png` or `sundy_*_*.png`) were opened or referenced.
- **References used**:
- `assets/art/v3/neon/part_a_sheet.png (own Part A sheet only)`
- **Post-processing**: Lossless RGB `.jpg` → `.png` conversion via Pillow (`1376×768` native scale, zero upscaling/downscaling).

## Verbatim Prompt(s)

### Pass 1 (2026-12-01 02:14:26 JST)

```text
Late-Victorian 1919 copperplate engraving character pose sheet in the exact artistic hand, ink color (#261B15 crisp dark sepia-brown ink), parallel and cross-hatching line weight, anatomical proportions, and scale of the reference image. On a COMPLETELY FLAT, SOLID, UNIFORM warm cream background (#FAF1DF) with ZERO gradients, ZERO watercolor wash, ZERO ground shadows, ZERO borders, ZERO props, and ZERO text or labels.

Show a SINGLE HORIZONTAL ROW of 3 full-body kneeling figures arranged left to right, all resting on the exact same invisible horizontal ground baseline near the bottom. Each kneeling figure occupies approximately 62% to 68% of the image height so their heads and torsos match the exact native scale of the standing figures in the reference sheet, with generous empty cream space above their heads and wide empty cream gaps separating the 3 figures. Quiet awe and historical dignity, zero caricature.

Match the exact faces, hairstyles, and clothing of the three rightmost figures (positions 5, 6, and 7) from the reference image:

1. Left figure (exact same West African man as the 5th figure from the left in the reference): Wearing the exact same woven wide-brim straw hat with ribbon band, light cream collared buttoned cotton work shirt with rolled sleeves, light cream cotton trousers, and lace-up leather boots. He is half-kneeling on one knee in a three-quarter view facing slightly right, one hand resting gently on his raised knee, the other arm relaxed naturally, head tilted clearly upward gazing at the sky in quiet awe.

2. Center figure (exact same West African woman as the 6th figure from the left in the reference): Wearing the exact same tied light cream headscarf with small tails at the back of the neck, light cream V-notch cotton blouse with pushed-up sleeves, full light cream gathered apron over a dark finely pleated underskirt, and dark leather shoes. She is kneeling gracefully on both knees in a three-quarter view facing slightly right, apron and dark pleated underskirt folded naturally around her knees on the invisible baseline, hands clasped loosely resting on her lap, head tilted clearly upward watching the sky in quiet awe.

3. Right figure (exact same bareheaded West African man as the 7th figure from the left in the reference): Short natural hair, exact same open-collar light cream cotton work shirt with rolled sleeves, dark cross-hatched belted work trousers, and dark leather work boots. He is half-kneeling on one knee in a three-quarter view facing slightly right, forearm resting lightly on his raised thigh, head tilted clearly upward gazing at the sky in quiet awe.

Clean isolated copperplate linework only, completely flat solid #FAF1DF cream background everywhere around and between all three figures, no cast shadows on the floor.
```

### Pass 2 (2026-12-01 02:14:45 JST)

```text
Late-Victorian 1919 copperplate engraving character pose sheet in the exact artistic hand, ink color (#261B15 crisp dark sepia-brown ink), parallel and cross-hatching line weight, anatomical proportions, and native human head/torso scale of the reference image. On a COMPLETELY FLAT, SOLID, UNIFORM warm cream background (#FAF1DF) with ZERO gradients, ZERO watercolor wash, ZERO floor lines, ZERO ground shadows or cast hatching beneath boots or knees, ZERO borders, ZERO props, and ZERO text or labels.

Show a SINGLE HORIZONTAL ROW of 3 full-body kneeling figures arranged left to right, all resting on the same invisible horizontal ground baseline near the bottom edge (with NO drawn line and NO shadow on the ground). IMPORTANT SCALE: Each kneeling figure must occupy only about 62% to 66% of the total image height so their heads and torsos match the exact native scale of the standing figures in the reference sheet, leaving a tall empty cream sky margin (about 28%–32% empty space) above their heads and wide empty cream gaps separating the 3 figures. Quiet awe and historical dignity, zero caricature.

Match the exact faces, hairstyles, and clothing of the three rightmost figures (positions 5, 6, and 7) from the reference image:

1. Left figure (exact same West African man as the 5th figure from the left in the reference): Wearing the exact same woven wide-brim straw hat with ribbon band, light cream collared buttoned cotton work shirt with rolled sleeves, light cream cotton trousers, and lace-up leather boots. Half-kneeling on one knee in a three-quarter view facing slightly right, one hand resting gently on his raised knee, head tilted clearly upward gazing at the eclipsed sky in quiet awe.

2. Center figure (exact same West African woman as the 6th figure from the left in the reference): Wearing the exact same tied light cream headscarf with small tails at the back of the neck, light cream V-notch cotton blouse with pushed-up sleeves, full light cream gathered apron over a dark finely pleated underskirt, and dark leather shoes. Kneeling gracefully on both knees in a three-quarter view facing slightly right, apron and dark pleated underskirt folded naturally around her knees, hands clasped loosely resting on her lap, head tilted clearly upward watching the eclipsed sky in quiet awe.

3. Right figure (exact same bareheaded West African man as the 7th figure from the left in the reference): Short natural hair, exact same open-collar light cream cotton work shirt with rolled sleeves, dark cross-hatched belted work trousers without cuffs, and dark leather work boots. Half-kneeling on one knee in a three-quarter view facing slightly right, forearm resting lightly across his raised thigh, head tilted clearly upward gazing at the eclipsed sky in quiet awe.

Pure isolated copperplate figures floating cleanly on completely flat solid #FAF1DF cream with absolutely NO hatching lines or shadows on the ground under their feet or knees.
```

### Pass 3 (2026-12-01 02:15:07 JST)

```text
Edit the first image (the 3 kneeling figures pose sheet) while maintaining strict fidelity to the copperplate engraving style, faces, clothing, ink color (#261B15), and completely flat solid warm cream background (#FAF1DF) of the second reference image.

Keep the exact composition, identities, faces, clothing, upward gazes, and poses of all three kneeling figures from the first image, and make ONLY these precise corrections:
1. REMOVE ALL horizontal ground-shadow hatching lines and marks on the floor beneath all three figures' boots, shoes, and knees. Just like the second reference image, the area beneath and around every boot, shoe, and knee must be 100% pure, blank, solid uniform cream (#FAF1DF) with zero floor lines or shadows.
2. Fix the center woman's feet for natural anatomy (only two feet, never three): remove the two extra shoe toes poking out beneath the front/bottom edge of her dark pleated underskirt so the pleated skirt hem drapes cleanly onto the invisible baseline, with her kneeling legs/shoes tucked naturally behind her beneath her skirt (keeping the single visible shoe/foot behind her knees, or two shoes side-by-side behind her).
3. Slightly scale down all three figures together by about 8% toward the bottom baseline so each kneeling figure occupies roughly 62%–68% of the image height, matching the exact native head/torso scale of the standing figures in the second reference image, with generous empty solid cream space above their heads and between the figures.

No borders, no text, no labels, no gradients, no ground shadows anywhere.
```
