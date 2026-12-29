# v2 release asset rights (REL-05)

**Pass.** All 58 asset paths in the REL-05 baseline have a source and survey entry, and are
covered or cleared. The four REL-05 image replacements have committed
provenance records. No licence conflict is confirmed. See
[remaining rights and notices](#remaining-rights-and-notices).

## Export scope

Audited v2.0.0 at `db92a61d4e2ea179c31b7f76e18ebb2f36fec969`. Godot 4.7.2
`--export-pack` produced identical 249-entry path lists for the macOS,
Windows Desktop and Linux presets. Each preset exports all resources, includes
the third-party notices and three OFL texts, and excludes `tests/*`,
`scenes/lookdev.tscn`, `scripts/lookdev.gd` and `assets/licensed/*`.
Godot skips the `art/` and `docs/` trees via their `.gdignore` files. The
in-play uses below follow the v2 scenes and the title-to-London
[art survey and PR log](design/ART_V2.md#v10--2026-11-30-1021-jst--vis-01-passes-whole-game-on-main).
[Export presets](../export_presets.cfg)

Rows use the project source paths for imported textures, fonts and audio. Each
import and its payload count as one asset. The native application icons derive
from the same icon sources. The REL-05 baseline count includes the four locale
catalogs (packed as `.po`) and ICU data. The five shipped notice
files are listed with the corresponding assets. Compiled scripts, scenes,
shaders, and Godot's generated project and index metadata are packaging and
implementation files. The pack contains no standalone baked shader cache,
model, or lookup texture beyond the images listed here. The Sundy finale adds 21 bundled images with [runtime provenance](../assets/art/v3/INDEX.md).

**Covered** means a source, credit and release rights basis are recorded.
**Missing record** means part of that chain or its delivery evidence is open.
**Licence conflict** means the evidence identifies a term incompatible with
the planned distribution. “Original” follows the project's provenance
convention for in-house material distributed by the project. A commit credit
for imported art identifies who checked in the file.

The Steam AI column marks pre-generated content, including derivatives that
retain generated material, and records when the source evidence shows no
generative AI. It also distinguishes bundled illustrations from the stage
copies players see. See the [Steamworks Content Survey guidance](https://partner.steamgames.com/doc/gettingstarted/contentsurvey).

## Visuals

ImageGen below means OpenAI's built-in image generation in Codex. The voyage,
title and vignette mappings use exact Git blob matches against the recorded
candidate JPEGs. The Cambridge exterior matches the **v3**
candidate JPEG, although the art log picked v2 for that batch.
ImageGen and Antigravity rows use the [recorded accounts](#image-generation-accounts).
“A” refers to the [foundation art trace](#foundation-art-trace). “B” refers
to the [open image rights questions](#remaining-rights-and-notices).

| Shipped path | Source and prompt or creation record | Author / production credit | Licence or release rights | Verdict and basis | Steam AI |
| --- | --- | --- | --- | --- | --- |
| `assets/art/plates/burlington_house.jpg` | ImageGen, Burlington House v2, journey batch 2026-11-28 JST | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/plates/cambridge_exterior.jpg` | ImageGen, Cambridge Observatory v3, journey batch b3 | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/plates/cambridge_tribunal.jpg` | ImageGen, text prompt and JPEG finishing in [#722 record](../assets/art/plates/cambridge_tribunal.jpg.md) | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/plates/cargo_steamer.jpg` | ImageGen, vignette `05-cargo-steamer`, candidate 2 | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/plates/funchal-v1.jpg` | ImageGen, [Funchal v1, journey batch 2026-11-28 JST](design/slice_principe/plates/journey-20261128/funchal-v1.jpg) | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/plates/principe_santo_antonio-v1.jpg` | ImageGen, [Santo António v1, journey batch 2026-11-28 JST](design/slice_principe/plates/journey-20261128/santo-antonio-v1.jpg) | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/plates/sobral_square.jpg` | OpenAI Images API, [REL-05 generation and #810 Pillow grade](../assets/art/plates/sobral_square.jpg.md) | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); regenerated from clean inputs in REL-05 | Pre-generated |
| `assets/art/plates/sundy_arrival.jpg` | ImageGen, Sundy arrival v3, journey batch b4 | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/plates/title_totality.jpg` | ImageGen, vignette `06-totality-ending`, candidate 1, source of title layers | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/portraits/ashby_engraving.jpg` | Antigravity, prompt and references in A | Eddington 1919 art project / Antigravity | B | Cleared — Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) | Pre-generated |
| `assets/art/portraits/cottingham_engraving.jpg` | ImageGen, [A-engraving prompt and generated A-print input](https://github.com/nurockplayer/eddington-1919/blob/303ebdabf9e7a5f45eec753e344d81e442ac157d/assets/portraits/cottingham_engraving.provenance.json). Exact blob match | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/portraits/eddington_engraving.jpg` | ImageGen, [engraving v1 prompt and generated neutral input](https://github.com/nurockplayer/eddington-1919/blob/407581ec637be1235110c68702c76b17eeccb5c0/assets/portraits/eddington_engraving.provenance.json). Exact blob match | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/portraits/kit_engraving.jpg` | OpenAI Images API, [REL-05 prompt, style input and Pillow grade](../assets/art/portraits/kit_engraving.jpg.md) | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); regenerated from clean inputs in REL-05 | Pre-generated |
| `assets/art/stages/cambridge_study_night.jpg` | Antigravity, prompt and references in A | Eddington 1919 art project / Antigravity | B | Cleared — Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) | Pre-generated |
| `assets/art/stages/darkroom_bench.jpg` | ImageGen, vignette `02-darkroom-bench`, candidate 1. Same bytes as the bundled vignette | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/stages/darkroom_tray.jpg` | ImageGen from the bench crop, with [prompt and conversion record](../assets/art/stages/darkroom_tray.md) in #715 | Eddington 1919 art project | B, including bench input | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/stages/london_press_desk.jpg` | Antigravity foundation art (A), OpenAI Images API plate edit, and [#810 generation and hue grade](../assets/art/stages/london_press_desk.jpg.md) | Eddington 1919 art project | B, including the desk input | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) and Google Terms of Service, Your content for the desk input ([terms](https://policies.google.com/terms?hl=en#toc-content)) | Pre-generated |
| `assets/art/stages/principe_camp.jpg` | Antigravity, prompt and references in A | Eddington 1919 art project / Antigravity | B | Cleared — Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) | Pre-generated |
| `assets/art/stages/principe_camp_arrival.jpg` | OpenAI Images API edit of the original camp with project portraits and the Sundy engraving, [#810 inputs, prompts and finishing](../assets/art/stages/principe_camp_arrival.jpg.md) | Eddington 1919 art project | B, including camp input | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) and Google Terms of Service, Your content for the camp input ([terms](https://policies.google.com/terms?hl=en#toc-content)) | Pre-generated |
| `assets/art/stages/principe_camp_debrief.jpg` | OpenAI Images API edit of the original camp with project portraits and the Sundy engraving, [#810 inputs, prompts and finishing](../assets/art/stages/principe_camp_debrief.jpg.md) | Eddington 1919 art project | B, including camp input | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) and Google Terms of Service, Your content for the camp input ([terms](https://policies.google.com/terms?hl=en#toc-content)) | Pre-generated |
| `assets/art/stages/voyage_chart_table.jpg` | ImageGen, text prompt and JPEG finishing in [#722 record](../assets/art/stages/voyage_chart_table.jpg.md) | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/vignettes/coelostat.jpg` | ImageGen, vignette `01-coelostat`, candidate 2 | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated (bundled) |
| `assets/art/vignettes/darkroom_bench.jpg` | ImageGen, vignette `02-darkroom-bench`, candidate 1 | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated (bundled; bench appears via stage copy) |
| `assets/art/vignettes/micrometer.jpg` | ImageGen, vignette `04-measuring-micrometer`, candidate 2 | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated (bundled) |
| `assets/art/vignettes/plate_box_loupe.jpg` | ImageGen, vignette `03-plate-box-holder-loupe`, candidate 2 | Eddington 1919 art project | B | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated (bundled) |
| `assets/art/depth/cambridge-back.png` | Hand-traced and backfilled from `cambridge_study_night.jpg` (A); [layer provenance](../assets/art/depth/PROVENANCE.md#engraving-depth-plates) | Eddington 1919 art project | Original edits, B for underlying plate | Cleared — Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)); local Pillow/OpenCV edits add no tool terms | Pre-generated |
| `assets/art/depth/cambridge-back-mid.png` | Hand-traced and backfilled from `cambridge_study_night.jpg` (A); [layer provenance](../assets/art/depth/PROVENANCE.md#engraving-depth-plates) | Eddington 1919 art project | Original edits, B for underlying plate | Cleared — Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)); local Pillow/OpenCV edits add no tool terms | Pre-generated |
| `assets/art/depth/cambridge-front-mid.png` | Hand-traced and backfilled from `cambridge_study_night.jpg` (A); [layer provenance](../assets/art/depth/PROVENANCE.md#engraving-depth-plates) | Eddington 1919 art project | Original edits, B for underlying plate | Cleared — Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)); local Pillow/OpenCV edits add no tool terms | Pre-generated |
| `assets/art/depth/cambridge-front.png` | Hand-traced study layer with OpenAI Images API figure from the graded REL-05 portrait and study crop, [prompt and compositing](../assets/art/depth/PROVENANCE.md#kit-in-cambridge-frontpng) and [#810 Pillow spectacles retouch](../assets/art/depth/cambridge-front.png.md) | Eddington 1919 art project | Original edits, B for figure and inputs | Cleared — Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for study input and OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) for generated figure; regenerated from clean inputs in REL-05 | Pre-generated |
| `assets/art/depth/cambridge-glass.png` | Traced rain mask from `cambridge_study_night.jpg` (A); [layer provenance](../assets/art/depth/PROVENANCE.md#engraving-depth-plates) | Eddington 1919 art project | Original edits, B for underlying plate | Cleared — Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)); local Pillow/NumPy rain-mask edit adds no tool terms | Pre-generated |
| `assets/art/depth/title-back.png` | Hand-traced and backfilled from `title_totality.jpg` | Eddington 1919 art project | Original edits, B for underlying plate | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/depth/title-back-mid.png` | Hand-traced and backfilled from `title_totality.jpg` | Eddington 1919 art project | Original edits, B for underlying plate | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/depth/title-front.png` | Hand-traced and backfilled from `title_totality.jpg` | Eddington 1919 art project | Original edits, B for underlying plate | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/depth/title-front-mid.png` | Hand-traced and backfilled from `title_totality.jpg` | Eddington 1919 art project | Original edits, B for underlying plate | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/depth/title-corona.png` | Procedural alpha mask traced from `title_totality.jpg` | Eddington 1919 art project | Original edits, B for underlying plate | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `assets/art/v3/sundy_far_hd.png` | OpenAI ImageGen (built-in); OpenCV 4.14.0 `dnn_superres` with FSRCNN ×2. [Provenance](../assets/art/v3/sundy_far_hd.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/sundy_mid_hd.png` | OpenAI ImageGen (built-in); Pillow and NumPy for the source mask; OpenCV 4.14.0 `dnn_superres` with FSRCNN ×2. [Provenance](../assets/art/v3/sundy_mid_hd.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/sundy_near_hd.png` | OpenAI ImageGen (built-in) for the batch 1 panorama; Pillow and NumPy for the source mask; OpenCV 4.14.0 `dnn_superres` with FSRCNN ×2. [Provenance](../assets/art/v3/sundy_near_hd.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/sundy_birds.png` | OpenAI ImageGen (built-in); alpha cleanup, resampling and cell alignment recorded in the provenance. [Provenance](../assets/art/v3/sundy_birds.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/cottingham_looking_up.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/cottingham_looking_up.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/cottingham_working.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/cottingham_working.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/eddington_looking_up.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/eddington_looking_up.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/eddington_relief.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/eddington_relief.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/eddington_working.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/eddington_working.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_man_cheering.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_man_cheering.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_man_kneeling.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_man_kneeling.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_man_looking_up.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_man_looking_up.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_man_working.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_man_working.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_straw_cheering.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_straw_cheering.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_straw_kneeling.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_straw_kneeling.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_straw_looking_up.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_straw_looking_up.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_straw_working.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_straw_working.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_woman_cheering.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_woman_cheering.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_woman_kneeling.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_woman_kneeling.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_woman_looking_up.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_woman_looking_up.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/v3/neon/worker_woman_working.png` | OpenAI `openai-image edit` (`gpt-image-2.6-sunburst`); Antigravity `generate_image` and Pillow for the source sheets; alpha cleanup and Lanczos resizing recorded in the edit record. [Provenance](../assets/art/v3/neon/worker_woman_working.png.md) | Eddington 1919 art project | B, including source inputs | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)); Google Terms of Service, Your content ([terms](https://policies.google.com/terms?hl=en#toc-content)) for Antigravity inputs | Pre-generated (bundled) |
| `assets/art/depth/title-haze.png` | Original procedural mask, Pillow and NumPy | Eddington 1919 art project | Original | Covered | No |
| `icon.svg` | [Hand-drawn SVG, A9](PROVENANCE.md#app-icon-a9) | Eddington 1919 project | Original | Covered | No |
| `assets/icon/icon_1024.png` | Godot rasterization of `icon.svg` in [#117](https://github.com/nurockplayer/eddington-1919/pull/117), also used for the macOS icon | Eddington 1919 project | Original | Covered | No |
| `assets/icon/icon.ico` | [Pillow conversion](../assets/icon/README) of `icon_1024.png`, also used for the Windows icon | Eddington 1919 project | Original | Covered | No |

## Additional v3 release assets

These paths are shipped by the v3 scenes. Their asset-specific provenance is
in the linked act, slice, or add-on licence record.

| Shipped path | Source | Author / production credit | Licence or release rights | Status | Steam AI |
| --- | --- | --- | --- | --- | --- |
| `addons/SunshineClouds2/NoiseTextures/bluenoise_Dither.png` | [SunshineClouds2 upstream revision](../addons/SunshineClouds2/UPSTREAM.md) | David House (Bonkahe) | [MIT](../addons/SunshineClouds2/LICENSE) | Covered | No |
| `addons/SunshineClouds2/NoiseTextures/curl_noise_varied.tga` | [SunshineClouds2 upstream revision](../addons/SunshineClouds2/UPSTREAM.md) | David House (Bonkahe) | [MIT](../addons/SunshineClouds2/LICENSE) | Covered | No |
| `slice3d/assets/foley/detent.wav` | [Original synthesized darkroom foley](PROVENANCE.md#slice-3d-foley) | Eddington 1919 project | Original | Covered | No |
| `slice3d/assets/foley/drum.wav` | [Original synthesized darkroom foley](PROVENANCE.md#slice-3-d-foley) | Eddington 1919 project | Original | Covered | No |
| `slice3d/assets/foley/glass.wav` | [Original synthesized darkroom foley](PROVENANCE.md#slice-3-d-foley) | Eddington 1919 project | Original | Covered | No |
| `slice3d/assets/ledger/IMFeENrm28P.ttf` | [Google Fonts upstream](https://github.com/google/fonts/blob/90abd17b4f97671435798b6147b698aa9087612f/ofl/imfellenglish/IMFeENrm28P.ttf) | Igino Marini | [SIL OFL 1.1](../slice3d/assets/ledger/IMFellEnglish-OFL.txt) | Covered | No |
| `v3/journal/assets/JournalFigures-Regular.ttf` | Subset of `slice3d/assets/ledger/IMFeENrm28P.ttf` renamed "Journal Figures", U+2033 added from the face's own stroke (`tools/subset_journal_figures.py`) | Igino Marini; modified for this project | [SIL OFL 1.1](../slice3d/assets/ledger/IMFellEnglish-OFL.txt) | Covered | No |
| `slice3d/assets/ledger/PinyonScript-Regular.ttf` | [Google Fonts upstream](https://github.com/google/fonts/blob/0b47e1b08b50836ad94e35c361000614cc7b1aa6/ofl/pinyonscript/PinyonScript-Regular.ttf) | Nicole Fally and The Pinyon Project Authors | [SIL OFL 1.1](../slice3d/assets/ledger/PinyonScript-OFL.txt) | Covered | No |
| `slice3d/assets/ledger/paper001_color.jpg` | [Paper 001](https://ambientcg.com/view?id=Paper001) | ambientCG | [CC0 1.0](https://docs.ambientcg.com/license/) | Covered | No |
| `slice3d/assets/ledger/paper001_roughness.jpg` | [Paper 001](https://ambientcg.com/view?id=Paper001) | ambientCG | [CC0 1.0](https://docs.ambientcg.com/license/) | Covered | No |
| `slice3d/assets/plates/oxford.png` | [Procedural bench plate generator](../slice3d/tools/generate_plates.gd) | Eddington 1919 contributors | Original | Covered | No |
| `slice3d/assets/plates/principe.png` | [Procedural bench plate generator](../slice3d/tools/generate_plates.gd) | Eddington 1919 contributors | Original | Covered | No |
| `slice3d/assets/wood/wood_table_large_diff_2k.jpg` | [Wood Table Large](https://polyhaven.com/a/wood_table_large) | Dimitrios Savva / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `slice3d/assets/wood/wood_table_large_nor_gl_2k.jpg` | [Wood Table Large](https://polyhaven.com/a/wood_table_large) | Dimitrios Savva / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `slice3d/assets/wood/wood_table_large_rough_2k.jpg` | [Wood Table Large](https://polyhaven.com/a/wood_table_large) | Dimitrios Savva / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act1_cambridge/assets/observing_book_left.png` | Original lettering and ruling on [Paper 001](https://ambientcg.com/view?id=Paper001), [Act 1 asset record](../v3/acts/act1_cambridge/LICENSES.md) | Eddington 1919 contributors and ambientCG | CC0 1.0 | Covered | No |
| `v3/acts/act1_cambridge/assets/observing_book_right.png` | Original lettering and ruling on [Paper 001](https://ambientcg.com/view?id=Paper001), [Act 1 asset record](../v3/acts/act1_cambridge/LICENSES.md) | Eddington 1919 contributors and ambientCG | CC0 1.0 | Covered | No |
| `v3/acts/act1_cambridge/assets/wooden_planks_diff_2k.jpg` | [Wooden Planks](https://polyhaven.com/a/wooden_planks), [Act 1 asset record](../v3/acts/act1_cambridge/LICENSES.md) | Charlotte Baglioni and Dario Barresi / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act1_cambridge/assets/wooden_planks_nor_gl_2k.jpg` | [Wooden Planks](https://polyhaven.com/a/wooden_planks), [Act 1 asset record](../v3/acts/act1_cambridge/LICENSES.md) | Charlotte Baglioni and Dario Barresi / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act1_cambridge/assets/wooden_planks_rough_2k.jpg` | [Wooden Planks](https://polyhaven.com/a/wooden_planks), [Act 1 asset record](../v3/acts/act1_cambridge/LICENSES.md) | Charlotte Baglioni and Dario Barresi / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act2_voyage/assets/deck_diffuse.jpg` | [Wood Floor Deck](https://polyhaven.com/a/wood_floor_deck), [Act 2 asset record](../v3/acts/act2_voyage/LICENSES.md) | Dimitrios Savva / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act2_voyage/assets/deck_nor_gl.jpg` | [Wood Floor Deck](https://polyhaven.com/a/wood_floor_deck), [Act 2 asset record](../v3/acts/act2_voyage/LICENSES.md) | Dimitrios Savva / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act2_voyage/assets/deck_rough.jpg` | [Wood Floor Deck](https://polyhaven.com/a/wood_floor_deck), [Act 2 asset record](../v3/acts/act2_voyage/LICENSES.md) | Dimitrios Savva / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act2_voyage/assets/metal_nor_gl.jpg` | [Metal Plate 02](https://polyhaven.com/a/metal_plate_02), [Act 2 asset record](../v3/acts/act2_voyage/LICENSES.md) | Rob Tuytel / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act2_voyage/assets/metal_rough.jpg` | [Metal Plate 02](https://polyhaven.com/a/metal_plate_02), [Act 2 asset record](../v3/acts/act2_voyage/LICENSES.md) | Rob Tuytel / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act2_voyage/assets/paint_diffuse.jpg` | [White Planks Clean](https://polyhaven.com/a/white_planks_clean), [Act 2 asset record](../v3/acts/act2_voyage/LICENSES.md) | Rob Tuytel / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act2_voyage/assets/paint_nor_gl.jpg` | [White Planks Clean](https://polyhaven.com/a/white_planks_clean), [Act 2 asset record](../v3/acts/act2_voyage/LICENSES.md) | Rob Tuytel / Poly Haven | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Covered | No |
| `v3/acts/act2_voyage/assets/paint_rough.jpg` | [White Planks Clean](https://polyhaven.com/a/white_planks_clean), [Act 2 asset record](../v3/acts/act2_voyage/LICENSES.md) | Rob Tuytel / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act2_voyage/assets/pencil_predictions.svg` | [Hand-drawn pencil paths](../v3/acts/act2_voyage/LICENSES.md) | Eddington 1919 contributors | Original CC0 strokes and geometry; public-domain positions | Covered | No |
| `v3/acts/act2_voyage/assets/wool_diffuse.jpg` | [Poly Wool Herringbone](https://polyhaven.com/a/poly_wool_herringbone), [Act 2 asset record](../v3/acts/act2_voyage/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/player_hand/coat_diffuse.jpg` | [Poly Wool Herringbone](https://polyhaven.com/a/poly_wool_herringbone), [player hand asset record](../v3/assets/player_hand/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/player_hand/coat_normal.jpg` | [Poly Wool Herringbone](https://polyhaven.com/a/poly_wool_herringbone), [player hand asset record](../v3/assets/player_hand/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/player_hand/cuff_diffuse.jpg` | [Rough Linen](https://polyhaven.com/a/rough_linen), [player hand asset record](../v3/assets/player_hand/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/player_hand/cuff_normal.jpg` | [Rough Linen](https://polyhaven.com/a/rough_linen), [player hand asset record](../v3/assets/player_hand/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/player_hand/skin_diffuse.png` | [MakeHuman system assets](https://static.makehumancommunity.org/assets/assetpacks/makehuman_system_assets.html) `young_lightskinned_male_diffuse2.png`, [player hand asset record](../v3/assets/player_hand/LICENSES.md) | Data Collection AB and MakeHuman Community | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Covered | No |
| `v3/acts/act2_voyage/assets/wool_nor_gl.jpg` | [Poly Wool Herringbone](https://polyhaven.com/a/poly_wool_herringbone), [Act 2 asset record](../v3/acts/act2_voyage/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act3_principe/act3-horizon-strip-v1-pale-v2-masks.png` | [Pale v2 horizon-mask record](../v3/acts/act3_principe/LICENSES.md) | edd-art | CC0-1.0 | Covered | Pre-generated |
| `v3/acts/act3_principe/act3-horizon-strip-v1.png` | [Painted horizon-strip record](../v3/acts/act3_principe/LICENSES.md) | edd-art | CC0-1.0 | Covered | Pre-generated |
| `v3/acts/act3_principe/bench-deal.jpg` | [Stained Pine](https://polyhaven.com/a/stained_pine), [Act 3 asset record](../v3/acts/act3_principe/LICENSES.md) | Jenelle van Heerden and Dario Barresi / Poly Haven | CC0-1.0 | Covered | No |
| `v3/acts/act3_principe/brown-mud-diffuse.jpg` | [Brown Mud 02](https://polyhaven.com/a/brown_mud_02), [Act 3 asset record](../v3/acts/act3_principe/LICENSES.md) | Rob Tuytel / Poly Haven | CC0-1.0 | Covered | No |
| `v3/acts/act3_principe/brown-mud-normal.jpg` | [Brown Mud 02](https://polyhaven.com/a/brown_mud_02), [Act 3 asset record](../v3/acts/act3_principe/LICENSES.md) | Rob Tuytel / Poly Haven | CC0-1.0 | Covered | No |
| `v3/acts/act3_principe/brown-mud-roughness.jpg` | [Brown Mud 02](https://polyhaven.com/a/brown_mud_02), [Act 3 asset record](../v3/acts/act3_principe/LICENSES.md) | Rob Tuytel / Poly Haven | CC0-1.0 | Covered | No |
| `v3/acts/act3_principe/frame-pine.jpg` | [Stained Pine](https://polyhaven.com/a/stained_pine), [Act 3 asset record](../v3/acts/act3_principe/LICENSES.md) | Jenelle van Heerden and Dario Barresi / Poly Haven | CC0-1.0 | Covered | No |
| `v3/acts/act3_principe/roof-linen-diffuse.jpg` | [Rough Linen](https://polyhaven.com/a/rough_linen), [Act 3 asset record](../v3/acts/act3_principe/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | CC0-1.0 | Covered | No |
| `v3/acts/act3_principe/rough-linen-normal.png` | [Rough Linen](https://polyhaven.com/a/rough_linen), [Act 3 asset record](../v3/acts/act3_principe/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | CC0-1.0 | Covered | No |
| `v3/acts/act3_principe/rough-linen-roughness.jpg` | [Rough Linen](https://polyhaven.com/a/rough_linen), [Act 3 asset record](../v3/acts/act3_principe/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | CC0-1.0 | Covered | No |
| `v3/acts/act4_darkroom/plate_labels.png` | Original procedural work by Codex, [Act 4 asset record](../v3/acts/act4_darkroom/LICENSES.md); added in `55758616` (PR #1260) | Eddington 1919 contributors | CC0 1.0 | Covered | No |
| `v3/acts/act4_darkroom/telegram.png` | Original procedural work by Codex, [Act 4 asset record](../v3/acts/act4_darkroom/LICENSES.md); added in `55758616` (PR #1260) | Eddington 1919 contributors | CC0 1.0 | Covered | No |
| `v3/acts/act4_darkroom/assets/poly_wool_herringbone_diff_1k.jpg` | [Poly Wool Herringbone](https://polyhaven.com/a/poly_wool_herringbone), [Act 4 asset record](../v3/acts/act4_darkroom/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act4_darkroom/assets/poly_wool_herringbone_nor_gl_1k.jpg` | [Poly Wool Herringbone](https://polyhaven.com/a/poly_wool_herringbone), [Act 4 asset record](../v3/acts/act4_darkroom/LICENSES.md) | colormass and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/acts/act5_london/assets/anonymous_portrait.jpg` | [Original portrait placeholder](../v3/acts/act5_london/LICENSES.md) | Eddington 1919 contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Covered | No |
| `v3/acts/act5_london/assets/eclipse_negative.png` | [Act 5 derivative of the bench plate](../v3/acts/act5_london/LICENSES.md) | Eddington 1919 contributors | CC0 1.0 | Covered | No |
| `v3/acts/act5_london/assets/seated_audience.glb` | [MakeHuman CC0 system assets and seated bake](../v3/acts/act5_london/LICENSES.md) | Data Collection AB, MakeHuman Community, and Eddington 1919 contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Covered | Baked from CC0 sources |
| `v3/assets/models/orrery_a_Burin-cut brass plate-albedo.png` | [Brass Pan 01 and model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/models/orrery_a_Burin-cut brass plate-normal.png` | [Brass Pan 01 and model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/models/orrery_a_Burin-cut brass plate-roughness.png` | [Brass Pan 01 and model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/models/orrery_a_Burin-cut silver dial-albedo.png` | [Model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Eddington 1919 contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Covered | No |
| `v3/assets/models/orrery_a_Burin-cut silver dial-normal.png` | [Model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Eddington 1919 contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Covered | No |
| `v3/assets/models/orrery_a_Burin-cut silver dial-roughness.png` | [Model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Eddington 1919 contributors | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | Covered | No |
| `v3/assets/models/orrery_a_Lathe-turned brass-albedo.png` | [Brass Pan 01 and model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/models/orrery_a_Lathe-turned brass-normal.png` | [Brass Pan 01 and model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/models/orrery_a_Lathe-turned brass-roughness.png` | [Brass Pan 01 and model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/models/orrery_a_Polished dark hardwood-albedo.png` | [Dark Wood and model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Dimitrios Savva, Dario Barresi and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/models/orrery_a_Polished dark hardwood-roughness.png` | [Dark Wood and model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Dimitrios Savva, Dario Barresi and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/models/orrery_a_Polished wheel brass-albedo.png` | [Brass Pan 01 and model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/assets/models/orrery_a_Polished wheel brass-roughness.png` | [Brass Pan 01 and model finish record](../v3/tools/blender_gen/orrery_a/LICENSES.md) | Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/settings/settings_case_dark_wood_diff_2k.jpg` | [Dark Wood](https://polyhaven.com/a/dark_wood), [settings case asset record](../v3/settings/LICENSES.md) | Dimitrios Savva, Dario Barresi and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/settings/settings_case_dark_wood_rough_1k.png` | [Dark Wood](https://polyhaven.com/a/dark_wood), [settings case asset record](../v3/settings/LICENSES.md) | Dimitrios Savva, Dario Barresi and Rico Cilliers / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/audio/stems/dome_wind.ogg` | [`v3/audio/synthesize.py` (#978), observatory wind](audio/SOURCES.md) | Eddington 1919 project | Original | Covered | No |
| `v3/audio/stems/hall.ogg` | [`v3/audio/synthesize.py` (#978), lecture-hall room tone](audio/SOURCES.md) | Eddington 1919 project | Original | Covered | No |
| `v3/audio/stems/night_rain.ogg` | [`v3/audio/synthesize.py` (#978), night rain](audio/SOURCES.md) | Eddington 1919 project | Original | Covered | No |
| `v3/journal/assets/brown_leather_albedo_1k.jpg` | [Brown Leather](https://polyhaven.com/a/brown_leather), [journal asset record](../v3/journal/LICENSES.md) | Rob Tuytel / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/journal/assets/brown_leather_nor_gl_1k.jpg` | [Brown Leather](https://polyhaven.com/a/brown_leather), [journal asset record](../v3/journal/LICENSES.md) | Rob Tuytel / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/journal/assets/brown_leather_rough_1k.jpg` | [Brown Leather](https://polyhaven.com/a/brown_leather), [journal asset record](../v3/journal/LICENSES.md) | Rob Tuytel / Poly Haven | [CC0 1.0](https://polyhaven.com/license) | Covered | No |
| `v3/journal/assets/laid_paper.png` | `v3/tools/blender_gen/journal/build_journal.py` (#984), procedural laid paper, [journal asset record](../v3/journal/LICENSES.md) | Eddington 1919 project | Original | Covered | No |
| `v3/journal/assets/paper_rustle.wav` | [`v3/tools/blender_gen/journal/build_journal.py` (#984), page-turn paper rustle](audio/SOURCES.md) | Eddington 1919 project | Original | Covered | No |
| `v3/campaign/corona.png` | Drawn by [`tools/campaign_art/corona.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/bench.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/brazil.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/catalogue.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/clockwork.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/college.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/eclipse.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/glass.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/hall.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/interval.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/january.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/lamp.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/november.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/paper.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/port.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/return.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/shelter.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/shore.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/steamer.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/campaign/prints/sundy.jpg` | Drawn by [`tools/campaign_art/prints.cpp`](../tools/campaign_art/README.md), no source image | Eddington 1919 contributors | Original | Covered | No |
| `v3/ridge/banana.png` | ImageGen, 2026-12-22, text prompt in the [ridge art record](../v3/ridge/ART.md) | Eddington 1919 art project | OpenAI Terms of Use, Content | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `v3/ridge/basalt.png` | ImageGen, 2026-12-22, text prompt in the [ridge art record](../v3/ridge/ART.md) | Eddington 1919 art project | OpenAI Terms of Use, Content | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `v3/ridge/bay.png` | ImageGen, 2026-12-22, text prompt in the [ridge art record](../v3/ridge/ART.md) | Eddington 1919 art project | OpenAI Terms of Use, Content | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `v3/ridge/portraits.png` | ImageGen, 2026-12-22, text prompt in the [ridge art record](../v3/ridge/ART.md) | Eddington 1919 art project | OpenAI Terms of Use, Content | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `v3/ridge/saddle.png` | ImageGen, 2026-12-22, text prompt in the [ridge art record](../v3/ridge/ART.md) | Eddington 1919 art project | OpenAI Terms of Use, Content | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `v3/ridge/timber.png` | ImageGen, 2026-12-22, text prompt in the [ridge art record](../v3/ridge/ART.md) | Eddington 1919 art project | OpenAI Terms of Use, Content | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `v3/ridge/trail.png` | ImageGen, 2026-12-22, text prompt in the [ridge art record](../v3/ridge/ART.md) | Eddington 1919 art project | OpenAI Terms of Use, Content | Cleared — OpenAI Terms of Use, Content ([terms](https://openai.com/policies/terms-of-use/#content)) | Pre-generated |
| `v3/ridge/foulard.jpg` | Procedural weave from [`tools/hero/weave.py`](../tools/hero/README.md) | Eddington 1919 contributors | Original | Covered | No |
| `v3/ridge/shirting.jpg` | Procedural weave from [`tools/hero/weave.py`](../tools/hero/README.md) | Eddington 1919 contributors | Original | Covered | No |
| `v3/ridge/twill.jpg` | Procedural weave from [`tools/hero/weave.py`](../tools/hero/README.md) | Eddington 1919 contributors | Original | Covered | No |
| `v3/ridge/kit.glb` | Adapted from [Vitruvian for CharMorph](https://github.com/Upliner/CharMorph-Vitruvian/tree/c252d1fc7f00ba59d87b66b3d32fa3471fc6ee44) and [Human Head](https://grab3d.com/models/anatomy/human-head/), [build notes](../tools/hero/README.md) | Sean Buckley, Olaf Delgado-Friedrichs, Grab3D and Eddington 1919 contributors | CC0 1.0 | Covered | No |
| `v3/ridge/observer.glb` | Adapted from [Vitruvian for CharMorph](https://github.com/Upliner/CharMorph-Vitruvian/tree/c252d1fc7f00ba59d87b66b3d32fa3471fc6ee44) and [Human Head](https://grab3d.com/models/anatomy/human-head/), [build notes](../tools/hero/README.md) | Sean Buckley, Olaf Delgado-Friedrichs, Grab3D and Eddington 1919 contributors | CC0 1.0 | Covered | No |

The [depth plate record](../assets/art/depth/PROVENANCE.md) and
[#721](https://github.com/nurockplayer/eddington-1919/pull/721) document
the Pillow/OpenCV compositing and each input. The [journey](design/SLICE_PRINCIPE.md#journey-plates--first-generated-batch-the-hand-holds-2026-11-28-1750-jst)
and [vignette](design/SLICE_PRINCIPE.md#object-vignettes-ending-plate-ornaments--generated-batch-two-2026-11-28-1753-jst)
logs link the prompt records in the director cache. Batch and candidate
identifiers above refer to manifests under the director cache at
`/Volumes/KIOXIA/eddington-1919-cache/director/`. The paths are `plates/journey/{2026-11-28,2026-11-28-b3,2026-11-29-b4,2026-11-29-b5}/manifest.json`
and `plates/vignettes/2026-11-28/manifest.json`.

The title uses the split plates and masks. The Cambridge lightbox samples the
study image, and the rain shader samples `cambridge-glass.png`. The eclipse
shader's cloud texture comes from [the simulation](../scripts/eclipse_sim.gd),
and the darkroom shader samples the [procedurally rendered negative](../scripts/plate_render.gd).
The station controls and sky hatching, lightbox trim, emulsion grain, desk
rules, telegram, and third-contact burst use procedural drawing and shaders
documented in the [v2 art log](design/ART_V2.md). The four files under
`assets/art/vignettes/` are bundled by the preset. The bench image also
appears in play via its stage copy.

### Image-generation accounts

Owner confirmed on 2026-12-01 JST that every Claude Code, Codex, DeepSeek API,
Antigravity and OpenAI account or API key used was the Owner's own, with no
shared, employer or third-party key. The Antigravity group covers
the five foundation JPEGs in the trace above and any other Antigravity output.
The Codex ImageGen group covers the ImageGen outputs in the visuals table,
including derived assets that use those outputs as inputs.

Owner confirmed on 2026-12-29 JST that the seven ImageGen pictures of 2026-12-22 in
`v3/ridge` (`banana`, `basalt`, `bay`, `portraits`, `saddle`, `timber`, `trail`) were
also made with the Owner's own account.

| Asset group | Tool | Account and plan |
| --- | --- | --- |
| Antigravity foundation JPEGs and any other Antigravity output | Antigravity `generate_image` | Google AI Pro, paid personal account |
| Codex ImageGen batches and their derived outputs | OpenAI ImageGen in Codex | ChatGPT Pro plan |

### Kit portrait source trace

`assets/portraits/kit_neutral.jpg` was added as a binary asset by #606 (commit `423719144ce69fcc84f140152655b38604f028a7`, 2026-11-28 JST). Its original source remains unverified, but the file is no longer shipped or referenced by play. The replacement `kit_engraving.jpg` and dependent `cambridge-front.png` use clean inputs and have committed REL-05 provenance records; see their rows below and the [Kit figure compositing record](../assets/art/depth/PROVENANCE.md#kit-in-cambridge-frontpng).

### Foundation art trace

Each of the five `git log --follow --all` paths starts at
[`f4a6e6aa`](https://github.com/nurockplayer/eddington-1919/commit/f4a6e6aaa61b5010555427f7af707fe6f7ddfc81),
committed by `tachikochoko`. The
[v2 merge](https://github.com/nurockplayer/eddington-1919/commit/b5b7507c42d6ad93252deb366e9df424e24ecf25)
credits Antigravity and adopts the tree of its second parent `568a4c87`.
The `legacy-v1` tag contains earlier likeness inputs. The five shipped blobs
match the second parent and the retained pacing and typography branch
commits `7b8cb37f` and `7ad0fa83`. Their old worktree directories
(`v2-pacing-zh` and `v2-typo-audio`) were absent. The retained branch
changes touch scripts and tests, and their cx-exec briefs
(`v2-pacing-zh-20261130-023440.proof` and
`v2-typo-audio-20261130-023437.proof`) concern pacing and typography/audio.
Filename searches in the repo docs, `.claude/` and the KIOXIA project
records turned up references and captures. The original outputs and prompt
calls were in the local Antigravity records.

Antigravity CLI session `83f70680-c21d-48cc-b5bf-fe1a4f26da9b`
lists the five new engravings in `walkthrough.md:32`. Each original below
is in `~/.gemini/antigravity-cli/brain/<session>/` and matches the shipped
JPEG byte for byte. The exact prompt and input paths are in the successful
`generate_image` call at `steps.idx = 5` in each read-only
`~/.gemini/antigravity-cli/conversations/<conversation>.db`. The tool
receipts identify Antigravity's `generate_image`. They contain no image
backend model identifier.

| Foundation asset | Original file and matching Git blob prefix | Prompt conversation and actual image inputs |
| --- | --- | --- |
| Ashby portrait | `ashby_engraving_1795892879012.jpg` · `2eba1b0d3eda` | `c5c96787-02b7-454f-b83c-9b82b1bb3ee2` · `eddington_engraving.jpg` for style, `ashby_neutral.jpg` for likeness |
| Kit portrait | `kit_engraving_1795892877612.jpg` · `203a0b979045` | `8ce3d522-1b09-4270-802c-3a374c7a1670` · `eddington_engraving.jpg` for style, `kit_neutral.jpg` for likeness |
| Cambridge study | `cambridge_study_night_1795892879330.jpg` · `0ba3abfa3f64` | `9cf788ad-c108-4efe-b452-5ac58bf429dd` · `06-totality-ending.jpg`, `02-darkroom-bench.jpg` |
| London press desk | `london_press_desk_1795892884473.jpg` · `7b93514474cc` | `114b4bf0-8e7a-4a4d-b48c-138a0625154d` · `burlington-house-v2.jpg`, `03-plate-box-holder-loupe.jpg` |
| Príncipe camp | `principe_camp_1795892881452.jpg` · `d3a43a13a938` | `287f92cc-feae-4cc1-a7ab-6b73ebf6e929` · `01-coelostat.jpg`, `sundy-arrival-v3.jpg` |

The earlier Ashby likeness is the generated p02 pick
`ashby_1917-P1-gpt-1-neutral`, reused from p01, as recorded in the
[portrait references at `19be1fd4`](https://github.com/nurockplayer/eddington-1919/blob/19be1fd4/art/people/REFERENCE.md#cambridge-people-slice-2026-10-26-jst).
The Kit likeness is the Sundy memory's toned print checked in by
[`42371914` / #606](https://github.com/nurockplayer/eddington-1919/pull/606)
and accepted in the [journey art log](design/SLICE_PRINCIPE.md) entry for
#606. Its raw input, tool and account are unknown — searched
`git log --follow` for `assets/portraits/kit_neutral.jpg`, the #606 body,
the portrait references, the journey art log and the director portrait manifests.
The Cottingham manifest identifies it as a reference for later work.
The other inputs are the Codex-generated portraits and plates recorded above.
### Player-facing narrative in scripts

The Antigravity walkthrough (`walkthrough.md:36`) records the Traditional
Chinese screenplay rewrite in
[`story_script_zh.gd` at `f4a6e6aa`](https://github.com/nurockplayer/eddington-1919/blob/f4a6e6aaa61b5010555427f7af707fe6f7ddfc81/scripts/v2/story_script_zh.gd).
[#741](https://github.com/nurockplayer/eddington-1919/pull/741) and its merge
commit [`c0004fab`](https://github.com/nurockplayer/eddington-1919/commit/c0004fab)
record Claude Code with Claude Fable 5.2 on the next rewrite, including the
title subtitle, Cambridge dialogue, darkroom and measurement text, and
telegram dialogue. The Fable account and plan are unknown — searched the PR
body, session reference and commit credits. These scripts are outside the
58-path asset count. Their player-facing text is pre-generated AI content
for the survey.

## Fonts

The [font provenance table](PROVENANCE.md#fonts) gives the pinned upstream
URL and SHA-256 for every row. The shipped notices are
[`OFL.txt`](../assets/fonts/OFL.txt),
[`LXGWWenKaiTC-OFL.txt`](../assets/fonts/LXGWWenKaiTC-OFL.txt),
[`NotoSerifTC-Variable-OFL.txt`](../assets/fonts/NotoSerifTC-Variable-OFL.txt), and
[`DejaVu-LICENSE.txt`](../assets/fonts/DejaVu-LICENSE.txt).

| Shipped path | Source | Author | Licence | Status | Steam AI |
| --- | --- | --- | --- | --- | --- |
| `assets/fonts/DejaVuSansMono.ttf` | [DejaVu Fonts 2.37](https://github.com/dejavu-fonts/dejavu-fonts/releases/tag/version_2_37) | Bitstream and DejaVu contributors | Bitstream Vera Font License (permissive), with DejaVu changes in the public domain | Cleared — shipped with the DejaVu licence | No |
| `assets/fonts/LibreBaskerville-Regular.ttf` | [Upstream font](https://github.com/impallari/Libre-Baskerville/blob/9852edf75ece3af500a5ec61245f94788c3d4633/fonts/ttf/LibreBaskerville-Regular.ttf) | Pablo Impallari and Rodrigo Fuenzalida | SIL OFL 1.1 | Cleared — shipped with [Libre Baskerville OFL](../assets/fonts/LibreBaskerville-OFL.txt) | No |
| `assets/fonts/LXGWWenKaiTC-Bold.ttf` | Google Fonts, LXGW WenKai TC Bold | LXGW WenKai Project Authors | SIL OFL 1.1 | Covered | No |
| `assets/fonts/LXGWWenKaiTC-Regular.ttf` | Google Fonts, LXGW WenKai TC Regular | LXGW WenKai Project Authors | SIL OFL 1.1 | Covered | No |
| `assets/fonts/NotoSansJP-Regular.otf` | Noto CJK Sans 2.004, JP OTF | Adobe and Google | SIL OFL 1.1 | Covered | No |
| `assets/fonts/NotoSansKR-Regular.otf` | Noto CJK Sans 2.004, KR OTF | Adobe and Google | SIL OFL 1.1 | Covered | No |
| `assets/fonts/NotoSansTC-Regular.otf` | Noto CJK Sans 2.004, TC OTF | Adobe and Google | SIL OFL 1.1 | Covered | No |
| `assets/fonts/NotoSerifJP-Game.otf` | Noto CJK Serif 2.003, JP OTF, FontTools subset with ja PO coverage | Adobe and Google | SIL OFL 1.1 | Covered | No |
| `assets/fonts/NotoSerifKR-Game.otf` | Noto CJK Serif 2.003, KR OTF, FontTools subset with ko PO coverage | Adobe and Google | SIL OFL 1.1 | Covered | No |
| `assets/fonts/NotoSerifTC-Game.otf` | Noto CJK Serif 2.003, TC OTF, FontTools subset with zh_TW PO coverage | Adobe and Google | SIL OFL 1.1 | Covered | No |
| `assets/fonts/NotoSerifTC-Variable.ttf` | Google Fonts, Noto Serif TC variable | Adobe and Google | SIL OFL 1.1 | Covered | No |

## Audio

The [audio source records](audio/SOURCES.md) give the source URLs, sample
commits, render steps, SHA-256 hashes, and 13 original synthesis entry
points. The recorded public-domain basis for the 1915 recording covers the US,
UK and EU. The VSCO 2 CE and VCSL recordings are credited in the shipped
[third-party notices](../THIRD_PARTY_NOTICES.md). The file and synthesis
records are checked by [`tools/audio_provenance.py`](../tools/audio_provenance.py).

The composition commits credit AI on the note data players hear.
[`6b14592f` / #76](https://github.com/nurockplayer/eddington-1919/commit/6b14592f)
credits Claude Opus 5.5 via Claude Code on the MIDI composition for
`cambridge_rain`, `departure_motif` and `coda_resolution`.
[`209a821a` / #93](https://github.com/nurockplayer/eddington-1919/commit/209a821a)
credits Codex on the `departure_promise` composition change.
The cue accounts and plans, and the Codex model for `departure_promise`, are
unknown — searched the score scripts, `git log --follow` for both composition
scripts, the composition commit credits and the [#76](https://github.com/nurockplayer/eddington-1919/pull/76)
and [#93](https://github.com/nurockplayer/eddington-1919/pull/93) bodies. The
Owner confirmed on 2026-12-01 JST that all accounts/API keys used were personal
and not shared, employer or third-party; the cited output terms therefore
apply to these runs.
All four cues are used by the [v2 audio director](../scripts/v2/audio_director.gd).

| Shipped path | Source | Author | Licence | Status | Steam AI |
| --- | --- | --- | --- | --- | --- |
| `assets/audio/gramophone_home_fires_1915.ogg` | Library of Congress National Jukebox, Victor 17881, excerpt | Frederick J. Wheeler, Walter B. Rogers, Ivor Novello and Lena Guilbert Ford | Public domain | Covered | No |
| `assets/music/cambridge_rain.ogg` | `compose_cambridge.py`, VSCO 2 CE, VCSL and project reed synthesis | Eddington 1919 project and Versilian Studios | Original + CC0 1.0 samples | Cleared — Anthropic Commercial Terms ([terms](https://www.anthropic.com/legal/commercial-terms)); Owner confirmed personal account on 2026-12-01 JST | Pre-generated (AI-assisted composition) |
| `assets/music/coda_resolution.ogg` | `compose_cues.py`, VSCO 2 CE, VCSL and project reed synthesis | Eddington 1919 project and Versilian Studios | Original + CC0 1.0 samples | Cleared — Anthropic Commercial Terms ([terms](https://www.anthropic.com/legal/commercial-terms)); Owner confirmed personal account on 2026-12-01 JST | Pre-generated (AI-assisted composition) |
| `assets/music/departure_motif.ogg` | `compose_cues.py`, VSCO 2 CE and project reed synthesis | Eddington 1919 project and Versilian Studios | Original + CC0 1.0 samples | Cleared — Anthropic Commercial Terms ([terms](https://www.anthropic.com/legal/commercial-terms)); Owner confirmed personal account on 2026-12-01 JST | Pre-generated (AI-assisted composition) |
| `assets/music/departure_promise.ogg` | `compose_cues.py`, VSCO 2 CE and VCSL | Eddington 1919 project and Versilian Studios | Original + CC0 1.0 samples | Cleared — OpenAI Service Terms ([terms](https://openai.com/policies/service-terms/)); Owner confirmed personal account on 2026-12-01 JST | Pre-generated (AI-assisted composition) |
| `assets/sfx/bed_birds.ogg` | Freesound 868965, excerpt | felix.blume | CC0 1.0 | Covered | No |
| `assets/sfx/bed_birds_lead_in.ogg` | Freesound 868965, low-passed excerpt | felix.blume | CC0 1.0 | Covered | No |
| `assets/sfx/bed_insects.ogg` | Freesound 669221, excerpt | felix.blume | CC0 1.0 | Covered | No |
| `assets/sfx/bed_surf.ogg` | BigSoundBank S1448, excerpt | Joseph Sardin | CC0 1.0 | Covered | No |

## Locale and engine data

| Shipped path | Source | Author / production credit | Licence or release rights | Status | Steam AI |
| --- | --- | --- | --- | --- | --- |
| `locale/en.po` | [#269 English draft](https://github.com/nurockplayer/eddington-1919/pull/269), Codex `gpt-6.1-sol` pilot and DeepSeek Flash full draft via Claude Code | Eddington 1919 localization team with AI assistance | C | Cleared with attribution and Owner personal-account confirmation ([policy](https://openai.com/policies/sharing-publication-policy/), confirmed 2026-12-01 JST) | Pre-generated |
| `locale/ja.po` | [#276 Japanese draft](https://github.com/nurockplayer/eddington-1919/pull/276), DeepSeek Flash via Claude Code, then [#279 revisions](https://github.com/nurockplayer/eddington-1919/pull/279) and lead review | Eddington 1919 localization team with AI assistance | C | Cleared with attribution and Owner personal-account confirmation ([policy](https://openai.com/policies/sharing-publication-policy/), confirmed 2026-12-01 JST) | Pre-generated |
| `locale/ko.po` | [#277 Korean draft](https://github.com/nurockplayer/eddington-1919/pull/277), DeepSeek Flash via Claude Code, then [#281 revisions](https://github.com/nurockplayer/eddington-1919/pull/281) and lead review | Eddington 1919 localization team with AI assistance | C | Cleared with attribution and Owner personal-account confirmation ([policy](https://openai.com/policies/sharing-publication-policy/), confirmed 2026-12-01 JST) | Pre-generated |
| `locale/zh_TW.po` | Project translations from [#585](https://github.com/nurockplayer/eddington-1919/pull/585) and later project edits | Eddington 1919 project | Original | Covered | No |
| `icudt_godot.dat` | Godot's packaged ICU data, [Godot 4.7.2 third-party record](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt) | Unicode, Inc. | [Unicode licence and ICU notice](../tools/godot-notices/COPYRIGHT.txt#L360). Package evidence below | Covered | No |

[#731](https://github.com/nurockplayer/eddington-1919/pull/731) added the
Godot [MIT licence](../tools/godot-notices/LICENSE.txt) and
[third-party copyright file](../tools/godot-notices/COPYRIGHT.txt) containing
the ICU notice and Unicode terms, alongside the project notices. The
[package-smoke receipt](https://github.com/nurockplayer/eddington-1919/actions/runs/46344299390)
checks them beside the Windows and Linux executables and in
`.app/Contents/Resources/` on macOS.

### C · Localization trace and strings shown in v2

The [localization handoff](HANDOFF_ARCHIVE.md#L648-L719) and the director's
`pilot-en-sol.md`, `en-full.md`, `ja-full.md` and `ko-full.md` briefs
record the selected English pilot and the full drafting assignments.
Under `~/.local/state/job-run/`, `lw-pilot-en-sol-20261107-143819/cmd`
launches `cx-exec -m gpt-6.1-sol`. The other receipts, listed below,
launch `ds-exec` through the Claude Code client. Each corresponding
`~/.claude/projects/` session has `message.model = deepseek-flash`.
The “Generated with Claude Code” footer in the three drafting PRs
identifies the client. The Japanese and Korean oracle revision commits
credit Claude Opus 5.5. The Codex, DeepSeek and Claude revision accounts
and plans are unknown — searched the director briefs, job commands, model
metadata, drafting PRs and revision commit credits. The ImageGen account
confirmation does not identify the accounts used for these translation jobs.

| Catalog | Job receipt (append `/cmd`) | Claude Code transcript ID |
| --- | --- | --- |
| en | `lw-en-full-20261107-153313` | `05062edd-5ab2-424e-91ca-8455d309b27c` |
| ja | `lw-ja-full-20261107-212810` | `e155dbb1-b257-4375-b51d-66a650363395` |
| ko | `lw-ko-full-20261107-212811` | `edb837af-632a-42d9-9145-6b60123e5070` |

[V2 disables automatic UI translation](../scripts/story.gd#L53-L55).
With en, ja or ko selected, the v2 runtime has four visible lookups in
these catalogs. [The window title](../scripts/l10n.gd#L71-L77) is set at
startup. [Act 3](../scripts/v2/act3_darkroom.gd#L644-L648) displays the
three [evidence reason templates](../scripts/judgment.gd#L110-L120) when
the combined measurement includes at least one plate. Numbers are filled
in at runtime. Act 3 uses the grade's `fit` and `clean` values to choose
its [scripted response](../scripts/v2/story_script_zh.gd#L190-L193).

| Visible catalog lookup | en | ja | ko |
| --- | --- | --- | --- |
| Native window title | `Eddington 1919: Beyond the Clouds` | `Eddington 1919：雲の向こう` | `Eddington 1919: 구름 너머` |
| Act 3 · measurement within twice the error (both English plural forms) | `Measured %.2f″ ± %.2f″ (plates: %d): within twice the error, that includes 1.75″ and rules out 0.87″.` | `測定値 %.2f″ ± %.2f″（%d枚）：誤差の2倍の範囲には1.75″が収まり、0.87″は除外される。` | `측정값 %.2f″ ± %.2f″(%d장): 오차의 2배 안에 1.75″가 들어가고, 0.87″는 배제됩니다.` |
| Act 3 · measurement with large error | `Measured %.2f″ ± %.2f″, but the error is still too large; we need the Sobral results and full measurements after we return home.` | `測定値 %.2f″ ± %.2f″、誤差はまだ大きすぎる。ソブラルの結果と、帰国後の完全な測定が要る。` | `측정값 %.2f″ ± %.2f″, 오차가 아직 너무 큽니다; 소브랄의 결과와 귀국 후의 완전한 측정이 필요합니다.` |
| Act 3 · mean star trailing | `Mean star trailing %.2f—the rate was not verified. The low result may come from the instrument rather than the stars.` | `星像の平均の流れは %.2f。追尾速度は未確認だった。低い値は星ではなく装置の影響かもしれない。` | `별상의 평균 끌림 %.2f. 추적 속도는 확인하지 못했다. 낮은 수치는 별이 아니라 장치 때문일 수 있다.` |

The title translations trace to #269, #276 and the Korean #281 revision.
The large-error reason traces to #269, #276 and #277. The twice-error
reason traces to [#371](https://github.com/nurockplayer/eddington-1919/pull/371)
for en and ja, and #277 for ko. The trailing reason entered all three in
[#356](https://github.com/nurockplayer/eddington-1919/pull/356). The two
later PRs supply the shipped edits. Tool and model for those edits are
unknown — searched the #356 and #371 bodies and catalog commit credits.

## Credits

Credits (recorded here pending an in-game credits location): English, Japanese and Korean text is AI-generated translation (DeepSeek, OpenAI Codex), revised with Claude by Anthropic.

## Remaining rights and notices

The four REL-05 replacements are documented in the visuals table and their provenance records: `kit_engraving.jpg`, `cambridge-front.png`, and `sobral_square.jpg` use OpenAI Images API generation; the source portrait `kit_neutral.jpg` is no longer shipped or referenced. The rights terms and source URLs linked in the shipped rows and records are the basis for each verdict. `sundy_arrival.jpg` uses project house and nameboard screenshots as inputs; neither contains material from `assets/licensed/` or HG assets, per the batch input record.

No open rights questions remain for the 57 shipped asset paths. The historical
source of `kit_neutral.jpg` remains unknown, but that file is not shipped or
referenced by play. The regenerated Kit portrait, Cambridge figure, and Sobral
plate have committed provenance records. The [Steam Content Survey draft](STEAM_CONTENT_SURVEY.md)
records the OpenAI Images API as the tool for those regenerated images.
