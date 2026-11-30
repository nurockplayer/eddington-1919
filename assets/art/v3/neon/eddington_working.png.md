# Provenance: `eddington_working.png`

- **Asset**: `assets/art/v3/neon/eddington_working.png` (225×616 RGBA PNG, native scale)
- **Subject**: Arthur Eddington working (both hands on wooden photographic plate holder)
- **Part**: Part A (from scratch)
- **Parent sheet**: `assets/art/v3/neon/part_a_sheet.png` (see [`part_a_sheet.png.md`](part_a_sheet.png.md) for full multi-pass history if applicable)
- **Account / Plan**: Owner's Google AI Pro plan (Antigravity `image-generator` subagent, `generate_image` tool; planner `gemini-4-hydrogen-tiered-high`)
- **Date (JST)**: 2026-12-01 02:12:17 JST (cutout verified 2026-12-01 08:56 JST)
- **Blindness compliance**: Zero Codex figure assets were opened or referenced.
- **References used**:
- `assets/art/v3/sundy_panorama.png (origin/v3/sundy)`
- `assets/art/stages/principe_camp.jpg (origin/v3/sundy)`
- `assets/art/plates/sundy_arrival.jpg (origin/v3/sundy)`
- **Post-processing**: Extracted at 100% native pixel scale from `part_a_sheet.png` via whole-sheet exterior background flood-fill (`dist < 24` from corner median ivory paper RGB) + 2D connected-component isolation + 1 px outer-rim alpha color-unmixing de-halo toward sepia ink (zero resizing, 4 px transparent padding). Visually inspected on a dark Prussian-indigo checkerboard backdrop.

## Verbatim Prompt (Final Generation Pass)

```text
A clean 16:9 wide character sprite sheet showing a SINGLE HORIZONTAL ROW OF EXACTLY 7 FULL-BODY STANDING FIGURES arranged side by side from left to right across the width of the canvas. Match ONLY the late-Victorian / 1919 scientific journal copperplate engraving linework, crisp tapered sepia black-brown ink (#261B15) hatching, realistic human proportions, and warm ivory cream paper color (#FAF1DF) from the reference images — do NOT include any scenery, palm trees, buildings, telescopes, or ground lines.

CRITICAL TECHNICAL & LAYOUT CONSTRAINTS:
- Background must be a COMPLETELY SOLID, UNIFORM, FLAT warm ivory cream (#FAF1DF) with ZERO watercolor wash, ZERO gradients, ZERO paper grain speckles, ZERO ground shadows, ZERO cast shadows, ZERO horizon lines, ZERO borders, ZERO dividing lines, and ZERO text, numbers, or labels anywhere.
- All 7 figures stand upright on the exact same invisible horizontal baseline, all at the same realistic human scale, each figure occupying 75% to 82% of the total image height, fully visible from top of head/hat to soles of shoes/boots, with comfortable empty ivory margin above and below and clear wide empty ivory gaps between every adjacent figure so no limbs, hats, or props touch.
- Pure fine copperplate engraving linework and cross-hatching in deep sepia black-brown ink (#261B15) only.

THE 7 STANDING FIGURES IN EXACT ORDER FROM LEFT TO RIGHT:
1. Arthur Eddington (working): 1919 British astronomer, age 36, slim build, clean-shaven, neat short hair, round wire-rimmed spectacles, dark three-piece wool suit (jacket, waistcoat, tie, trousers, dark shoes). Three-quarter view facing slightly right, both hands holding a thin flat rectangular wooden photographic plate holder (a flat dark-slide cassette, NOT a camera with a lens) at chest/waist height as if slotting it into a stand.
2. Arthur Eddington (looking up): The exact same man (age 36, slim, clean-shaven, round wire-rimmed spectacles, identical dark three-piece suit and shoes), standing straight, head tilted upward gazing at the sky, arms relaxed at his sides.
3. Edwin Cottingham (working): 1919 British clockmaker, age ~50, sturdy build, neat period mustache, buttoned dark waistcoat over a white shirt with sleeves rolled to the forearms, dark trousers, leather boots. Three-quarter view leaning very slightly forward, both hands carefully holding and turning a small brass clockwork winding key/knob at waist height.
4. Edwin Cottingham (looking up): The exact same man (age ~50, sturdy build, period mustache, buttoned dark waistcoat, white rolled-sleeve shirt, dark trousers, boots), standing straight, head tilted upward gazing at the sky, hands paused calmly near waist/sides.
5. Roça Sundy worker 1 — man in straw hat (looking up): West African man in 1919 Príncipe period work clothes — woven wide-brim straw hat, light cotton work shirt with rolled sleeves, simple work trousers, boots — dignified natural upright stance, head tilted upward watching the sky, realistic finely engraved features, zero caricature.
6. Roça Sundy worker 2 — woman with headscarf (looking up): West African woman in 1919 Príncipe period work clothes — neatly tied cotton headscarf, simple cotton blouse, full long work skirt and apron, simple shoes — dignified poised upright stance, head tilted upward watching the sky, realistic finely engraved features, zero caricature.
7. Roça Sundy worker 3 — bareheaded man with rolled sleeves (looking up): West African man in 1919 Príncipe period work clothes — bareheaded with short natural hair, light cotton work shirt with open collar and rolled sleeves, dark work trousers, boots — dignified natural upright stance, head tilted upward watching the sky, realistic finely engraved features, zero caricature.
```
