# Provenance: `burlington_hall_empty_v1.jpg`

- **Timestamp**: 2026-12-03 17:26 JST
- **Actor**: `edd-gemini` (Owner interactive workbench)
- **Purpose**: London Finale `C-lite` Beat 1 (6 Nov 1919, Burlington House empty hall under Kneller's Newton portrait)
- **Tool & raw generation metadata**: See verbatim `burlington_hall_v1_raw.md` (`openai-image edit --size 1536x1024 --quality high --image assets/art/plates/burlington_house.jpg --ref assets/art/stages/london_press_desk.jpg`).
- **Files**:
  - `burlington_hall_empty_v1.jpg` (1376x768 16:9 stage-ready crop, SHA-256: `2a6a1ba8c869456c58165b4fb57915eb2323b771584bcd3e50e4d6bef88fdfeb`)
  - `burlington_hall_v1_raw_1536x1024.png` (unmodified 1536x1024 output, SHA-256: `0d84a8cef48fe068978ccb66c3b896d64cb3bb6adf6d9200ca5a203f0d4e0249`)
  - `zoom-2x-wall-newton-screen.png` (2x point-zoom crops of sunlit paneled wall, Newton portrait, and lantern-slide eclipse screen)
  - `ingame-sim-1600x900.png` (1600x900 full-bleed preview with a restrained caption band)
- **Historical & visual notes**:
  - Zero human figures / zero crowd faces anywhere in the hall; Kneller's framed Newton portrait is the sole face presiding over the empty lectern and benches.
  - The lantern-slide screen shows a contact-positive 1919 eclipse slide (dark lunar disc, bright corona + May 1919 upper-right prominence, bright stars), historically accurate for magic-lantern projection in a meeting hall; if `edd-art` prefers an inverted negative look on the screen, we can re-render strictly inside the screen frame without regenerating the hall.
- **Disclosure note**: If accepted by `edd-art`, add rows to `docs/ASSET_RIGHTS_V2.md` and `docs/STEAM_CONTENT_SURVEY.md` in the same PR so `REL-05` stays green.
- Date: 2026-12-03 17:25:42 JST
- Cost (USD): 0.058951
- endpoint: /v1/images/edits
- model: gpt-image-2.6-sunburst
- size: 1536x1024
- quality: high
- background: auto
- output_format: png
- n: 1
- image[]: /Users/tachikoma/Developer/eddington-1919/assets/art/plates/burlington_house.jpg (sha256 3eab744bda6948f64e2add8f104887c7553b6ab4ab8419e25044f7a121996bd2)
- image[]: /Users/tachikoma/Developer/eddington-1919/assets/art/stages/london_press_desk.jpg (sha256 8ce57697ff0bc09d57cbf3700f9ab978920a857c2f272dfea1ed2ebb397d307b)

## Prompt

Re-engrave this exact 1919 Royal Society meeting hall at Burlington House, London, seen from the back along the central aisle looking toward the front dais, but transform it into a COMPLETELY EMPTY, SILENT HALL with ZERO people, ZERO audience, ZERO speakers, and ZERO human figures anywhere in the room. Keep the tall Georgian windows on the left casting crisp diagonal afternoon winter sunlight across the empty rows of dark wooden benches and chairs on both sides of the central aisle, the paneled walls, fluted pilasters, coffered ceiling, and classic pedimented doorway on the right. On the front dais stands an empty wooden lectern and speaker's table (with a small glass carafe and open folio, nobody standing there). Directly behind and above the dais on the center back wall hangs a large, clearly recognizable, finely engraved framed oil portrait of Sir Isaac Newton (after Godfrey Kneller's 1689 likeness: flowing shoulder-length curly hair, calm penetrating gaze, crisp white cravat, inside an ornate wooden frame) presiding quietly over the empty hall — this framed portrait is the ONLY face in the entire image. Beside the dais on the right-center stands a tall wooden-framed Victorian magic-lantern projection screen displaying a clear 1919 total solar eclipse astronomical glass negative plate (pale cream-grey lunar disc surrounded by dark engraved radial corona streamers, a prominent dark solar prominence on the upper-right limb, and crisp tiny dark star dots). Strictly match the exact 19th-century warm sepia-brown copperplate burin line-engraving style of both reference images on warm aged cream paper (#f5ebd6): ALL tone created solely by crisp tapered burin hatching and cross-hatching lines, full-bleed framing to the edges (no vignette cutoffs), strictly NO halftone dots, NO mechanical moiré screen pattern on the walls, NO stipple grain, NO airbrush gradients, NO modern elements, and ZERO people.
## Installed plate: screen-only v2 retouch

- **Timestamp**: 2026-12-03 20:05 JST
- **Actor**: `edd-gemini` (Owner interactive workbench)
- **Purpose**: London Finale `C-lite` Beat 1 (`#810` / `#880`), applying `edd-art`'s screen-only retouch (`issuecomment-7372324698`): flame-like upper-right prominence + projected slightly warm glass negative plate inside the lantern screen.
- **Base image**: `burlington-hall-v1/burlington_hall_v1_raw_1536x1024.png` (see v1 provenance).
- **Retouch metadata**: See verbatim `burlington_hall_v2_raw.md` (`openai-image edit --size 1536x1024 --quality high --image burlington_hall_v1_raw_1536x1024.png --mask burlington_screen_oa_mask.png`).
- **Strict Mask Composite**: Aligned (`dx=0, dy=0`) and composited strictly inside `burlington_screen_strict_mask.png` onto untouched `v1`. Pixel diff outside screen bbox `(1030, 318, 1260, 522)` is strictly **0 px / 0 value** (`diff.getbbox() == None`). Cropped with exact v1 16:9 window `(0, 71, 1536, 928)` → `1376x768`.
- **Files**:
  - `burlington_hall_empty_v2.jpg` (1376×768 stage-ready, SHA-256: `d8ddc243b7b25d7f76de55e3572705539c336e6a05992f9a3eb68fa043401ac9`)
  - `burlington_hall_v2_comp_1536x1024.png` (lossless 1536×1024 composite)
  - `screen-2x-before-after.png` (2× point-zoom of lantern screen v1 vs v2)
  - `ingame-sim-1600x900.png` (1600×900 full-bleed preview)
  - `burlington_screen_strict_mask.png`, `burlington_screen_oa_mask.png`, `burlington_hall_v2_raw.md`

### Retouch generation metadata

- Date: 2026-12-03 20:04:29 JST
- Cost (USD): 0.054998
- endpoint: /v1/images/edits
- model: gpt-image-2.6-sunburst
- size: 1536x1024
- quality: high
- background: auto
- output_format: png
- n: 1
- image[]: /Volumes/KIOXIA/eddington-1919-cache/workbench-art-20261202/burlington-hall-v1/burlington_hall_v1_raw_1536x1024.png (sha256 0d84a8cef48fe068978ccb66c3b896d64cb3bb6adf6d9200ca5a203f0d4e0249)
- mask: /Users/tachikoma/.gemini/antigravity-cli/brain/58b56bd8-1dc6-4ece-8853-7597b42af68d/scratch/burlington_screen_oa_mask.png (sha256 d9776345161bf0d9ffbea2b47adf1ec135baaa6714b0ce2f6bf834558322275e)

## Prompt

Edit ONLY the masked rectangular projection area inside the wooden lantern-slide screen on the right, replacing the black positive eclipse image with a slightly warm projected astronomical GLASS NEGATIVE of the 29 May 1919 total solar eclipse (matching the player's own darkroom and desk plates). The projected screen field is a slightly warm pale ivory-grey luminous cloth lit by a Victorian magic lantern (soft warm grey-cream, slightly darker toward the corners like lantern vignetting, NOT cold blue and NOT pure white). In the center sits the unexposed pale cream-grey circular lunar disc, surrounded immediately by a rich dark sepia-black inverted negative solar corona with delicate tapered copperplate-engraved radial streamers fading outward. On the upper-right limb of the lunar disc, show an authentic dark flame-like eruptive solar prominence (jagged flame/feather plume shooting outward from the limb — strictly NOT a ringed crescent or second moon). Scatter crisp, tiny dark sepia-black ink star dots of the Hyades field across the pale projected screen (with two or three tiny astrometric cross-tick marks). Match the exact 19th-century warm sepia copperplate burin line-engraving hand of the surrounding hall — pure tapered line hatching only, strictly NO halftone dots, NO stipple grain, NO colour tint. Do not alter the wooden screen frame, the white inner border, Newton's portrait, or anything else in the hall.