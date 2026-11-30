# v2 release asset rights (REL-05)

**Fail.** Of 57 shipped asset paths, 22 are covered and 35 have a missing
record (31 visual assets, three locale catalogs and one engine data file).
No licence conflict is confirmed. See [DECISION](#decision).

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
from the same icon sources. The 57-path count includes the four locale
catalogs (packed as `.po`) and ICU data. The four shipped notice
files are listed with the corresponding assets. Compiled scripts, scenes,
shaders, and Godot's generated project and index metadata are packaging and
implementation files. The pack contains no standalone baked shader cache,
model, or lookup texture beyond the images listed here.

**Covered** means a source, credit and release rights basis are recorded.
**Missing record** means part of that chain or its delivery evidence is open.
**Licence conflict** means the evidence identifies a term incompatible with
the planned distribution. “Original” follows the project's provenance
convention for in-house material distributed by the project. A commit credit
for imported art identifies who checked in the file.

## Visuals

ImageGen below means OpenAI's built-in image generation in Codex. The voyage,
title and vignette mappings use exact Git blob matches against the recorded
candidate JPEGs. The Cambridge exterior and Sobral square match the **v3**
candidate JPEGs, although the art log picked v2 for those earlier batches.
“A” and “B” refer to the missing records in [DECISION](#decision).

| Shipped path | Source and prompt or creation record | Author / production credit | Licence or release rights | Status |
| --- | --- | --- | --- | --- |
| `assets/art/plates/burlington_house.jpg` | ImageGen, Burlington House v2, journey batch 2026-11-28 JST | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/cambridge_exterior.jpg` | ImageGen, Cambridge Observatory v3, journey batch b3 | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/cambridge_tribunal.jpg` | ImageGen, text prompt and JPEG finishing in [#722 record](../assets/art/plates/cambridge_tribunal.jpg.md) | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/cargo_steamer.jpg` | ImageGen, vignette `05-cargo-steamer`, candidate 2 | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/sobral_square.jpg` | ImageGen, Sobral square v3, journey batch b5 | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/sundy_arrival.jpg` | ImageGen, Sundy arrival v3, journey batch b4 | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/title_totality.jpg` | ImageGen, vignette `06-totality-ending`, candidate 1, source of title layers | Eddington 1919 art project | B | Missing record |
| `assets/art/portraits/ashby_engraving.jpg` | AI assistance recorded in the [notices](../THIRD_PARTY_NOTICES.md). Exact tool, input and prompt open (A) | Unknown | B | Missing record |
| `assets/art/portraits/cottingham_engraving.jpg` | ImageGen, [A-engraving prompt and generated A-print input](https://github.com/nurockplayer/eddington-1919/blob/303ebdabf9e7a5f45eec753e344d81e442ac157d/assets/portraits/cottingham_engraving.provenance.json). Exact blob match | Eddington 1919 art project | B | Missing record |
| `assets/art/portraits/eddington_engraving.jpg` | ImageGen, [engraving v1 prompt and generated neutral input](https://github.com/nurockplayer/eddington-1919/blob/407581ec637be1235110c68702c76b17eeccb5c0/assets/portraits/eddington_engraving.provenance.json). Exact blob match | Eddington 1919 art project | B | Missing record |
| `assets/art/portraits/kit_engraving.jpg` | AI assistance recorded in the [notices](../THIRD_PARTY_NOTICES.md). Exact tool, input and prompt open (A) | Unknown | B | Missing record |
| `assets/art/stages/cambridge_study_night.jpg` | Added in [v2 foundation](https://github.com/nurockplayer/eddington-1919/commit/f4a6e6aaa61b5010555427f7af707fe6f7ddfc81). Original image source open (A) | Unknown | Unknown | Missing record |
| `assets/art/stages/darkroom_bench.jpg` | ImageGen, vignette `02-darkroom-bench`, candidate 1. Same bytes as the bundled vignette | Eddington 1919 art project | B | Missing record |
| `assets/art/stages/darkroom_tray.jpg` | ImageGen from the bench crop, with [prompt and conversion record](../assets/art/stages/darkroom_tray.md) in #715 | Eddington 1919 art project | B, including bench input | Missing record |
| `assets/art/stages/london_press_desk.jpg` | Added in v2 foundation. Original image source open (A) | Unknown | Unknown | Missing record |
| `assets/art/stages/principe_camp.jpg` | Added in v2 foundation. Original image source open (A) | Unknown | Unknown | Missing record |
| `assets/art/stages/voyage_chart_table.jpg` | ImageGen, text prompt and JPEG finishing in [#722 record](../assets/art/stages/voyage_chart_table.jpg.md) | Eddington 1919 art project | B | Missing record |
| `assets/art/vignettes/coelostat.jpg` | ImageGen, vignette `01-coelostat`, candidate 2 | Eddington 1919 art project | B | Missing record |
| `assets/art/vignettes/darkroom_bench.jpg` | ImageGen, vignette `02-darkroom-bench`, candidate 1 | Eddington 1919 art project | B | Missing record |
| `assets/art/vignettes/micrometer.jpg` | ImageGen, vignette `04-measuring-micrometer`, candidate 2 | Eddington 1919 art project | B | Missing record |
| `assets/art/vignettes/plate_box_loupe.jpg` | ImageGen, vignette `03-plate-box-holder-loupe`, candidate 2 | Eddington 1919 art project | B | Missing record |
| `assets/art/depth/cambridge-back.png` | Hand-traced and backfilled from `cambridge_study_night.jpg` | Eddington 1919 art project, source author open (A) | Original edits, underlying rights open | Missing record |
| `assets/art/depth/cambridge-back-mid.png` | Hand-traced and backfilled from `cambridge_study_night.jpg` | Eddington 1919 art project, source author open (A) | Original edits, underlying rights open | Missing record |
| `assets/art/depth/cambridge-front-mid.png` | Hand-traced and backfilled from `cambridge_study_night.jpg` | Eddington 1919 art project, source author open (A) | Original edits, underlying rights open | Missing record |
| `assets/art/depth/cambridge-front.png` | Hand-traced study layer with ImageGen Kit figure from the study and Kit portrait, [#727 prompt and compositing](../assets/art/depth/PROVENANCE.md#kit-in-cambridge-frontpng) | Eddington 1919 art project, source authors open (A) | Original edits, B for figure and open input rights | Missing record |
| `assets/art/depth/cambridge-glass.png` | Traced rain mask from `cambridge_study_night.jpg` | Eddington 1919 art project, source author open (A) | Original edits, underlying rights open | Missing record |
| `assets/art/depth/title-back.png` | Hand-traced and backfilled from `title_totality.jpg` | Eddington 1919 art project | Original edits, B for underlying plate | Missing record |
| `assets/art/depth/title-back-mid.png` | Hand-traced and backfilled from `title_totality.jpg` | Eddington 1919 art project | Original edits, B for underlying plate | Missing record |
| `assets/art/depth/title-front.png` | Hand-traced and backfilled from `title_totality.jpg` | Eddington 1919 art project | Original edits, B for underlying plate | Missing record |
| `assets/art/depth/title-front-mid.png` | Hand-traced and backfilled from `title_totality.jpg` | Eddington 1919 art project | Original edits, B for underlying plate | Missing record |
| `assets/art/depth/title-corona.png` | Procedural alpha mask traced from `title_totality.jpg` | Eddington 1919 art project | Original edits, B for underlying plate | Missing record |
| `assets/art/depth/title-haze.png` | Original procedural mask, Pillow and NumPy | Eddington 1919 art project | Original | Covered |
| `icon.svg` | [Hand-drawn SVG, A9](PROVENANCE.md#app-icon-a9) | Eddington 1919 project | Original | Covered |
| `assets/icon/icon_1024.png` | Godot rasterization of `icon.svg`, also used for the macOS icon | Eddington 1919 project | Original | Covered |
| `assets/icon/icon.ico` | [Pillow conversion](../assets/icon/README) of `icon_1024.png`, also used for the Windows icon | Eddington 1919 project | Original | Covered |

The [depth plate record](../assets/art/depth/PROVENANCE.md) describes the
Pillow/OpenCV compositing and lists each input. The [journey](design/SLICE_PRINCIPE.md#journey-plates--first-generated-batch-the-hand-holds-2026-11-28-1750-jst)
and [vignette](design/SLICE_PRINCIPE.md#object-vignettes-ending-plate-ornaments--generated-batch-two-2026-11-28-1753-jst)
logs link the prompt records in the director cache. Batch and candidate
identifiers above refer to `plates/journey/{2026-11-28,2026-11-28-b3,2026-11-29-b4,2026-11-29-b5}/manifest.json`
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

## Fonts

The [font provenance table](PROVENANCE.md#fonts) gives the pinned upstream
URL and SHA-256 for every row. The shipped notices are
[`OFL.txt`](../assets/fonts/OFL.txt),
[`LXGWWenKaiTC-OFL.txt`](../assets/fonts/LXGWWenKaiTC-OFL.txt), and
[`NotoSerifTC-Variable-OFL.txt`](../assets/fonts/NotoSerifTC-Variable-OFL.txt).

| Shipped path | Source | Author | Licence | Status |
| --- | --- | --- | --- | --- |
| `assets/fonts/LXGWWenKaiTC-Bold.ttf` | Google Fonts, LXGW WenKai TC Bold | LXGW WenKai Project Authors | SIL OFL 1.1 | Covered |
| `assets/fonts/LXGWWenKaiTC-Regular.ttf` | Google Fonts, LXGW WenKai TC Regular | LXGW WenKai Project Authors | SIL OFL 1.1 | Covered |
| `assets/fonts/NotoSansJP-Regular.otf` | Noto CJK Sans 2.004, JP OTF | Adobe and Google | SIL OFL 1.1 | Covered |
| `assets/fonts/NotoSansKR-Regular.otf` | Noto CJK Sans 2.004, KR OTF | Adobe and Google | SIL OFL 1.1 | Covered |
| `assets/fonts/NotoSansTC-Regular.otf` | Noto CJK Sans 2.004, TC OTF | Adobe and Google | SIL OFL 1.1 | Covered |
| `assets/fonts/NotoSerifJP-Game.otf` | Noto CJK Serif 2.003, JP OTF, FontTools subset | Adobe and Google | SIL OFL 1.1 | Covered |
| `assets/fonts/NotoSerifKR-Game.otf` | Noto CJK Serif 2.003, KR OTF, FontTools subset | Adobe and Google | SIL OFL 1.1 | Covered |
| `assets/fonts/NotoSerifTC-Game.otf` | Noto CJK Serif 2.003, TC OTF, FontTools subset | Adobe and Google | SIL OFL 1.1 | Covered |
| `assets/fonts/NotoSerifTC-Variable.ttf` | Google Fonts, Noto Serif TC variable | Adobe and Google | SIL OFL 1.1 | Covered |

## Audio

The [audio source records](audio/SOURCES.md) give the source URLs, sample
commits, render steps, SHA-256 hashes, and 13 original synthesis entry
points. The recorded public-domain basis for the 1915 recording covers the US,
UK and EU. The VSCO 2 CE and VCSL recordings are credited in the shipped
[third-party notices](../THIRD_PARTY_NOTICES.md).

| Shipped path | Source | Author | Licence | Status |
| --- | --- | --- | --- | --- |
| `assets/audio/gramophone_home_fires_1915.ogg` | Library of Congress National Jukebox, Victor 17881, excerpt | Frederick J. Wheeler, Walter B. Rogers, Ivor Novello and Lena Guilbert Ford | Public domain | Covered |
| `assets/music/cambridge_rain.ogg` | `compose_cambridge.py`, VSCO 2 CE, VCSL and project reed synthesis | Eddington 1919 project and Versilian Studios | Original + CC0 1.0 samples | Covered |
| `assets/music/coda_resolution.ogg` | `compose_cues.py`, VSCO 2 CE, VCSL and project reed synthesis | Eddington 1919 project and Versilian Studios | Original + CC0 1.0 samples | Covered |
| `assets/music/departure_motif.ogg` | `compose_cues.py`, VSCO 2 CE and project reed synthesis | Eddington 1919 project and Versilian Studios | Original + CC0 1.0 samples | Covered |
| `assets/music/departure_promise.ogg` | `compose_cues.py`, VSCO 2 CE and VCSL | Eddington 1919 project and Versilian Studios | Original + CC0 1.0 samples | Covered |
| `assets/sfx/bed_birds.ogg` | Freesound 868965, excerpt | felix.blume | CC0 1.0 | Covered |
| `assets/sfx/bed_insects.ogg` | Freesound 669221, excerpt | felix.blume | CC0 1.0 | Covered |
| `assets/sfx/bed_surf.ogg` | BigSoundBank S1448, excerpt | Joseph Sardin | CC0 1.0 | Covered |

## Locale and engine data

| Shipped path | Source | Author / production credit | Licence or release rights | Status |
| --- | --- | --- | --- | --- |
| `locale/en.po` | [#269 English draft](https://github.com/nurockplayer/eddington-1919/pull/269), including model pilot `pilot-en-sol` and Claude Code work | Eddington 1919 project with AI assistance | C | Missing record |
| `locale/ja.po` | [#276 Japanese draft](https://github.com/nurockplayer/eddington-1919/pull/276) and [#279 revisions](https://github.com/nurockplayer/eddington-1919/pull/279), Claude Code and lead review | Eddington 1919 project with AI assistance | C | Missing record |
| `locale/ko.po` | [#277 Korean draft](https://github.com/nurockplayer/eddington-1919/pull/277) and [#281 revisions](https://github.com/nurockplayer/eddington-1919/pull/281), Claude Code and lead review | Eddington 1919 project with AI assistance | C | Missing record |
| `locale/zh_TW.po` | Project translations from [#585](https://github.com/nurockplayer/eddington-1919/pull/585) and later project edits | Eddington 1919 project | Original | Covered |
| `icudt_godot.dat` | Godot's packaged ICU data, [Godot 4.7.2 third-party record](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt) | Unicode, Inc. | Unicode licence. Delivery evidence open (D) | Missing record |

## DECISION

- **A · Foundation art provenance.** Supply the input/source, author, and
  prompt/tool if generated for `ashby_engraving.jpg`, `kit_engraving.jpg`,
  `cambridge_study_night.jpg`, `london_press_desk.jpg`, and
  `principe_camp.jpg`. Record the corresponding source rights, including
  inputs carried into Kit's foreground and the Cambridge masks. Confirm any
  AI use in the v2 screenplay and other player-facing text as part of the
  survey sign-off.
- **B · Generated visual rights.** Confirm the applicable account terms and
  the publisher's rights to distribute the generated outputs and their inputs.
  The prompt records establish generation, and the [OpenAI individual terms](https://openai.com/policies/terms-of-use/)
  and [Services Agreement](https://openai.com/policies/services-agreement/)
  describe output rights for the applicable user or customer. The records
  reviewed do not identify which terms apply to these runs or document the
  publisher's distribution rights. This includes the generated base images
  inherited by the title cuts and the darkroom tray.
- **C · Locale rights and disclosure.** Confirm the distribution rights
  for the AI-assisted en, ja and ko catalogs, identify the English pilot's
  exact tool/model, and confirm which assisted strings appear in the v2
  player-facing UI before finalizing the survey. The catalogs ship and
  [the window-title lookup](../scripts/l10n.gd#L71-L77) uses them.
- **D · Engine notice delivery.** The packed notices cite a credits screen
  for Godot and its bundled licences. The v2 scene and script set has no
  such screen. Record where the Godot and ICU copyright and permission
  notices will accompany the distribution. The upstream ICU record
  establishes the source and licence.
