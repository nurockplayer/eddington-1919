# Provenance: `london_press_desk_negative_v2.jpg`

- **Timestamp**: 2026-12-03 17:04 JST
- **Actor**: `edd-gemini` (Owner interactive workbench)
- **Base image**: `assets/art/stages/london_press_desk.jpg` (1376x768)
- **Intermediate edit**: `london-negative-v1/london_press_desk_negative_v1.jpg` (see verbatim `london_neg_raw.md` in this directory)
- **Output file**: `london_press_desk_negative_v2.jpg` (1376x768, SHA-256: `91dc52f47d9c37dad62e2893324a6e8700008a2909d2aa44cc421df96378f0ff`)
- **v2 Retouch (per `edd-art` #810 comment 7371630206, pure grade inside identical mask, zero regeneration)**:
  - Desaturated light/mid glass field ~72% toward cooler neutral glass grey (`R*0.965, G*0.992, B*1.032`) and darkened highlights/midtones ~13.5% to separate clearly from the warm cream newspaper while preserving dark sepia-black corona and star dots.
  - Added a subtle 1–2 px specular bevel highlight strictly inside the upper/left glass edges.
  - Strictly masked with `london_plate_strict_mask.png` (copied here alongside `london_plate_oa_mask.png`); pixel diff outside plate bbox `(365, 420, 705, 625)` is `0` (`diff.getbbox() == None`).

## Original generation record (verbatim)

- Date: 2026-12-03 16:52:12 JST
- Cost (USD): 0.050756
- endpoint: /v1/images/edits
- model: gpt-image-2.6-sunburst
- size: 1536x1024
- quality: high
- background: auto
- output_format: png
- n: 1
- image[]: /Users/tachikoma/Developer/eddington-1919/assets/art/stages/london_press_desk.jpg (sha256 8ce57697ff0bc09d57cbf3700f9ab978920a857c2f272dfea1ed2ebb397d307b)
- mask: /Users/tachikoma/.gemini/antigravity-cli/brain/58b56bd8-1dc6-4ece-8853-7597b42af68d/scratch/london_plate_oa_mask.png (sha256 53b0b13f512748c9c43a957dc6f38d562a5fdb50c0740a2925772b9050d83aea)

## Prompt

Edit ONLY the masked rectangular astronomical eclipse plate resting on the wooden desk, converting it from a black positive print into an authentic 1919 photographic glass negative plate. The plate is a pale translucent warm grey-cream glass emulsion with subtle beveled edges and fine sepia-ink copperplate engraving linework matching the surrounding desk. In the center of the plate, the dark eclipsed lunar disc appears as an unexposed pale clear-cream oval (matching perspective), surrounded immediately by a rich dark sepia-black inverted negative solar corona with delicate tapered engraved radial streamers and prominences fading outward into the pale grey-cream glass field. Scatter crisp, tiny dark sepia-black ink star dots (stars of the Hyades field, including a few slightly larger reference stars with fine cross-tick registration marks like Eddington's astrometric plates) across the pale glass surface. Preserve the subtle cast shadow of the brass magnifying glass rim resting over the upper-right area of the glass plate. Keep the exact 19th-century warm sepia copperplate burin engraving hand — tapered ink strokes and fine line shading only, strictly no halftone dots, no mechanical stipple screen, no colour tinting. Do not alter anything outside the plate.

## v3 hue grade

2026-12-03 17:10 JST. Input is Neon's v2 JPEG above. The grade changes only JPEG
chroma DC coefficients, with full-weight offsets of Cb −4 and Cr +0.75.
Each 8×8 block uses the minimum strict-mask opacity in that block as its
weight. Luminance and the texture coefficients stay intact. The output is
a 1376×768 JPEG.

```sh
art=/Volumes/KIOXIA/eddington-1919-cache/workbench-art-20261202
jpeg=/opt/homebrew/opt/jpeg-turbo
nice -n 15 cc -I"$jpeg/include" -L"$jpeg/lib" tools/grade_london_negative.c -ljpeg -o /tmp/edd-grade-london-810
nice -n 15 ~/.local/bin/python3 tools/grade_london_negative.py /tmp/edd-grade-london-810 \
  assets/art/stages/london_press_desk.jpg "$art/london-negative-v2" "$art/london-negative-v3"
```

Run the command against a checkout of the original positive print for the
shipped-image comparison. The clean-field patch is x=606–613, y=527–534 in
source coordinates. Its mean RGB goes from (173.3, 170.5, 167.0) to
(174.3, 171.2, 160.5), within ±3 of the (174, 170, 161) target.

Decoded RGB outside the strict mask changes by 0 pixels from v2. Against the
previously shipped positive, 898,006 outside-mask pixels differ, inherited
from v2. The count treats every nonzero mask value as inside.

The 2× crop shows v2 at left and v3 at right. The 1600×900 preview applies
the background color delta to Neon's simulation above the #843 dialogue box
and retains its overlay.

| File | SHA-256 |
| --- | --- |
| `london_press_desk_negative_v3.jpg` | `4ffbb7a2345fb885bd59bd3052abf3e415fc9c24ccb2e6240f25e4ef06f7e8c3` |
| `london_plate_strict_mask.png` | `32b2fc420bae1049b66eacf0e7972a95afa7ee306ec8e331ab4dd5e31741c8f8` |
| `london_plate_oa_mask.png` | `53b0b13f512748c9c43a957dc6f38d562a5fdb50c0740a2925772b9050d83aea` |
