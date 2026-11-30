# Sundy art

## Batch 2

Draw far, mid, and near in that order over the game sky. Each plate is 3738 × 1684 RGBA, exactly **2.000×** the batch‑1 width and height with the same origin. Normalized figure spots can be reused. For native pixel coordinates multiply both axes by 2.

| Plate | Contents | Provenance |
| --- | --- | --- |
| [Far](sundy_far_hd.png) | Continuous sea, hills, house, and terrain behind the camp and palms | [Prompt and processing](sundy_far_hd.md) |
| [Mid](sundy_mid_hd.png) | Shelter, instruments, and clearing extended behind foreground foliage | [Prompt and processing](sundy_mid_hd.md) |
| [Near](sundy_near_hd.png) | Framing palms, banana leaves, and low foliage | [Source and processing](sundy_near_hd.md) |

- **Registration.** Matched nine 48 × 48 px landmark windows from the palm, camp, house, hill, and foreground to the downsampled composite over batch‑1 paper. Mean displacement was **0.25 batch‑1 px** (mean Δx −0.20 px, Δy −0.10 px).
- **Far coverage.** **0.00%** fully transparent pixels from the sea line (HD row 966) through the bottom of the plate.
- **Mid coverage.** **0.00%** fully transparent pixels where the near layer covers the mid-depth clearing, measured below the clearing contour traced across the width. Across the entire near silhouette, **55.72%** of the mid plate is transparent, allowing the far landscape and game sky above the clearing to show through. Far and mid together have **0.00%** fully transparent pixels under the near silhouette below the sea line.

| Person | Working | Cheering | Kneeling |
| --- | --- | --- | --- |
| Brimmed-hat worker | [Plate box](sundy_worker_hat_working.png) · [provenance](sundy_worker_hat_working.md) | [Hat raised](sundy_worker_hat_cheering.png) · [provenance](sundy_worker_hat_cheering.md) | [Looking up](sundy_worker_hat_kneeling.png) · [provenance](sundy_worker_hat_kneeling.md) |
| Headscarf worker | [Bracing the post](sundy_worker_headscarf_working.png) · [provenance](sundy_worker_headscarf_working.md) | [Clapping](sundy_worker_headscarf_cheering.png) · [provenance](sundy_worker_headscarf_cheering.md) | [Looking up](sundy_worker_headscarf_kneeling.png) · [provenance](sundy_worker_headscarf_kneeling.md) |
| Rolled-sleeves worker | [Coiling rope](sundy_worker_rolled_sleeves_working.png) · [provenance](sundy_worker_rolled_sleeves_working.md) | [Both arms up](sundy_worker_rolled_sleeves_cheering.png) · [provenance](sundy_worker_rolled_sleeves_cheering.md) | [Looking up](sundy_worker_rolled_sleeves_kneeling.png) · [provenance](sundy_worker_rolled_sleeves_kneeling.md) |

- [Eddington relief](sundy_eddington_relief.png) has his head bowed and one hand on the plate box. [Provenance](sundy_eddington_relief.md)
- [Birds](sundy_birds.png) is a 960 × 192 RGBA sheet, five 192 × 192 cells left to right with zero gutters. Frames 0–3 are wings up, out, down, and recovering, with a common beak anchor at (125, 94) in each cell. Frame 4 is the perched flock taking off. [Provenance](sundy_birds.md)

## Batch 1

The panorama layers share one 1869 × 842 canvas and the same origin. Draw `sundy_far.png`, `sundy_mid.png`, and `sundy_near.png` in that order over the game sky. With a flat RGB (254, 240, 219) paper backing, the composite matches `sundy_panorama.png` with a maximum absolute RGB channel difference of **0**. The split preserves the visible pixels of a single engraving. Areas occluded in that engraving are transparent in the corresponding layers, so large parallax offsets can expose gaps.

The figure cutouts are tightly trimmed at native sheet scale. The working poses include a plate holder or clockwork drive and its stand.

| File | Dimensions and mode | Size (bytes) |
| --- | --- | ---: |
| `INDEX.md` | — | 2,729 |
| [`sundy_cottingham_looking_up.md`](sundy_cottingham_looking_up.md) | — | 3,381 |
| [`sundy_cottingham_looking_up.png`](sundy_cottingham_looking_up.png) | 179 × 573 RGBA | 177,488 |
| [`sundy_cottingham_working.md`](sundy_cottingham_working.md) | — | 3,399 |
| [`sundy_cottingham_working.png`](sundy_cottingham_working.png) | 211 × 560 RGBA | 203,752 |
| [`sundy_eddington_looking_up.md`](sundy_eddington_looking_up.md) | — | 3,380 |
| [`sundy_eddington_looking_up.png`](sundy_eddington_looking_up.png) | 179 × 584 RGBA | 172,843 |
| [`sundy_eddington_working.md`](sundy_eddington_working.md) | — | 3,395 |
| [`sundy_eddington_working.png`](sundy_eddington_working.png) | 227 × 561 RGBA | 211,203 |
| [`sundy_far.md`](sundy_far.md) | — | 2,647 |
| [`sundy_far.png`](sundy_far.png) | 1869 × 842 RGBA | 620,819 |
| [`sundy_figure_sheet.md`](sundy_figure_sheet.md) | — | 3,044 |
| [`sundy_figure_sheet.png`](sundy_figure_sheet.png) | 1254 × 1254 RGB | 1,974,864 |
| [`sundy_mid.md`](sundy_mid.md) | — | 2,656 |
| [`sundy_mid.png`](sundy_mid.png) | 1869 × 842 RGBA | 1,438,914 |
| [`sundy_near.md`](sundy_near.md) | — | 2,640 |
| [`sundy_near.png`](sundy_near.png) | 1869 × 842 RGBA | 1,023,673 |
| [`sundy_panorama.md`](sundy_panorama.md) | — | 2,462 |
| [`sundy_panorama.png`](sundy_panorama.png) | 1869 × 842 RGB | 2,668,485 |
| [`sundy_worker_hat_looking_up.md`](sundy_worker_hat_looking_up.md) | — | 3,386 |
| [`sundy_worker_hat_looking_up.png`](sundy_worker_hat_looking_up.png) | 207 × 595 RGBA | 208,265 |
| [`sundy_worker_headscarf_looking_up.md`](sundy_worker_headscarf_looking_up.md) | — | 3,394 |
| [`sundy_worker_headscarf_looking_up.png`](sundy_worker_headscarf_looking_up.png) | 215 × 584 RGBA | 233,755 |
| [`sundy_worker_rolled_sleeves_looking_up.md`](sundy_worker_rolled_sleeves_looking_up.md) | — | 3,398 |
| [`sundy_worker_rolled_sleeves_looking_up.png`](sundy_worker_rolled_sleeves_looking_up.png) | 182 × 591 RGBA | 188,110 |
