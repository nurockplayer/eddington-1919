# Edwin Cottingham adjusting the clockwork drive

OpenAI ImageGen (built-in), 2026-12-01 JST.

Derived from [`sundy_figure_sheet.png`](sundy_figure_sheet.png).

## References

- `assets/art/stages/principe_camp.jpg` — copperplate linework and paper tone.
- `assets/art/plates/sundy_arrival.jpg` — copperplate linework and paper tone.

## Prompt

> Use case: historical-scene. Generate a high native-resolution square copperplate engraving figure sheet, ideally 1536×1536 or larger, for the Roça Sundy 1919 eclipse camp. The attached reference plates are examples of period copperplate linework and warm ivory paper tone. Exactly seven independent full-length subjects from head to shoe, isolated on perfectly plain unprinted warm ivory paper, arranged in two rows: four in the top row in equal width cells with centers at 12.5%, 37.5%, 62.5% and 87.5%; three in the lower row with centers at 17%, 50%, 83%. Each figure approximately 42% of the full canvas height, with equal standing scale across rows, generous clear paper gutters between every silhouette, nothing crossing between cells, and all feet fully visible. Top row left to right: (1) Arthur Eddington, 36-year-old slim clean-shaven British astronomer with neatly side-parted dark hair, dark 1919 suit, working with both hands at a small photographic plate holder at waist height (minimal attachment of holder on a narrow wooden trestle within his cell); (2) the same Eddington in identical clothing and appearance, upright looking upward at the eclipsed sun, three-quarter profile with his chin clearly lifted; (3) Edwin Cottingham, older British clockmaker, in waistcoat and rolled-up shirt sleeves, adjusting a small exposed brass clockwork drive at waist height (minimal narrow wooden stand within his cell); (4) the same Cottingham in identical clothing and appearance standing and looking upward in three-quarter profile, chin clearly lifted. Bottom row: three distinct adult Black São Toméan plantation workers of Roça Sundy, observing the eclipse with dignified natural postures and individual features, all standing with chins lifted and eyes looking distinctly upward. Give them practical period work clothes of 1919: one man in a loose collarless shirt and sturdy trousers, one woman in a practical blouse, long work skirt and tied headscarf, and one man in a light cotton work shirt with rolled sleeves and high-waisted trousers. Realistic human anatomy and scale, subtle individual facial features, expressions of quiet concentration, no caricature. Each figure anchored only by their own feet with no drawn ground and no cast shadow. Match the reference's late-Victorian copperplate hand: black-brown ink, tapered directional crosshatching and stippling, distinct fine dark contours, tonal values entirely from engraved line density. Warm ivory paper with no texture overlay. No gray wash, airbrush, text, labels, numbering, borders, signatures, panels, scenery, ground line, photographic texture or cropping.

## Post-processing

Cropped the sheet at Pillow bounds (620, 0, 927, 625). Masked paper connected to the exterior or to a marked gap between limbs or equipment. Kept interior engraving highlights opaque and estimated edge coverage from local contrast, using neighboring silhouette colors for the edge pixels. Used Pillow, NumPy, and SciPy. Trimmed to the visible bounds and saved in RGBA at native scale.
