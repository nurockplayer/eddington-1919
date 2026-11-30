# Provenance: `worker_woman_working.png`

- **Asset**: `assets/art/v3/neon/worker_woman_working.png` (291×644 RGBA PNG, native scale)
- **Subject**: Roça Sundy worker 2 (woman with headscarf) steadying a timber shelter post
- **Part**: Part B (consistency — working & relief)
- **Parent sheet**: `assets/art/v3/neon/part_b1_working_relief.png` (see [`part_b1_working_relief.png.md`](part_b1_working_relief.png.md) for full multi-pass history if applicable)
- **Account / Plan**: Owner's Google AI Pro plan (Antigravity `image-generator` subagent, `generate_image` tool; planner `gemini-4-hydrogen-tiered-high`)
- **Date (JST)**: 2026-12-01 02:15:04 JST (cutout verified 2026-12-01 08:56 JST)
- **Blindness compliance**: Zero Codex figure assets were opened or referenced.
- **References used**:
- `assets/art/v3/neon/part_a_sheet.png (own Part A sheet only)`
- **Post-processing**: Extracted at 100% native pixel scale from `part_b1_working_relief.png` via whole-sheet exterior background flood-fill (`dist < 24` from corner median ivory paper RGB) + 2D connected-component isolation + 1 px outer-rim alpha color-unmixing de-halo toward sepia ink (zero resizing, 4 px transparent padding). Sealed the 3 px top rim of the sunlit timber post before exterior flood-fill so the post wood stayed opaque, then flood-filled and de-haloed the enclosed arm-to-post negative-space loop (2,395 px). Visually inspected on a dark Prussian-indigo checkerboard backdrop.

## Verbatim Prompt (Final Generation Pass)

```text
Edit this 16:9 late-Victorian copperplate engraving pose sheet to have EXACTLY 4 FULL-BODY STANDING FIGURES in a single horizontal row on a completely flat, solid, uniform warm cream background (#FAF1DF):

1. COMPLETELY REMOVE the extra smaller young man/boy wearing suspenders who is standing between the bareheaded standing man (3rd figure) and Arthur Eddington (far right). Replace that space with completely blank, flat, uniform #FAF1DF warm cream background, and adjust the horizontal spacing so that the 4 remaining figures are evenly distributed across the 16:9 width with generous empty cream gaps between adjacent figures (nothing touching).
2. Keep the exact 4 figures from left to right unchanged in identity, face, clothing, pose, proportions (~78% image height), crisp sepia ink (#261B15), and copperplate cross-hatching:
   - Position 1 (far left): Worker 1 (West African man in wide-brim woven straw hat, light rolled-sleeve shirt, light trousers, boots) carrying the closed rectangular wooden plate box with both hands at waist height.
   - Position 2 (second from left): Worker 2 (West African woman in tied headscarf, light blouse, full apron over dark pleated skirt, dark shoes) steadying the straight vertical wooden timber shelter post with both hands.
   - Position 3 (third from left): Worker 3 (bareheaded West African man with short natural hair, open-collar rolled-sleeve light shirt, dark belted trousers, dark boots) standing alertly on standby, head level looking forward/slightly left, left hand at his belt/waist.
   - Position 4 (far right): Arthur Eddington (clean-shaven man with round wire-rimmed spectacles, dark three-piece wool suit with tie and watch chain, dark shoes) standing beside the stacked pair of wooden crates holding the closed wooden plate box, his right hand resting steadily on top of the plate box and his head gently bowed downward in quiet relief.
3. REMOVE all faint horizontal ground shadow lines or floor strokes under the woman's shoes, under the bottom of the wooden post, under the wooden crates, and under Eddington's shoes. Keep ZERO ground shadows, ZERO floor lines, ZERO watercolor wash, ZERO borders, and ZERO text anywhere—only crisp copperplate line engraving on completely flat #FAF1DF cream paper.
```
