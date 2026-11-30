# v2 release asset rights (REL-05)

**Fail.** Of 57 shipped asset paths, 22 are covered and 35 have a missing
record (31 visual assets, three locale catalogs and one engine data file).
No licence conflict is confirmed. See the [remaining rights and notices](#remaining-rights-and-notices).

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
“A” refers to the [foundation art trace](#foundation-art-trace). “B” refers
to the [generated image rights](#decision) for both tools and their inputs.

| Shipped path | Source and prompt or creation record | Author / production credit | Licence or release rights | Status |
| --- | --- | --- | --- | --- |
| `assets/art/plates/burlington_house.jpg` | ImageGen, Burlington House v2, journey batch 2026-11-28 JST | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/cambridge_exterior.jpg` | ImageGen, Cambridge Observatory v3, journey batch b3 | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/cambridge_tribunal.jpg` | ImageGen, text prompt and JPEG finishing in [#722 record](../assets/art/plates/cambridge_tribunal.jpg.md) | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/cargo_steamer.jpg` | ImageGen, vignette `05-cargo-steamer`, candidate 2 | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/sobral_square.jpg` | ImageGen, Sobral square v3, journey batch b5 | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/sundy_arrival.jpg` | ImageGen, Sundy arrival v3, journey batch b4 | Eddington 1919 art project | B | Missing record |
| `assets/art/plates/title_totality.jpg` | ImageGen, vignette `06-totality-ending`, candidate 1, source of title layers | Eddington 1919 art project | B | Missing record |
| `assets/art/portraits/ashby_engraving.jpg` | Antigravity, prompt and references in A | Eddington 1919 art project / Antigravity | B | Missing record |
| `assets/art/portraits/cottingham_engraving.jpg` | ImageGen, [A-engraving prompt and generated A-print input](https://github.com/nurockplayer/eddington-1919/blob/303ebdabf9e7a5f45eec753e344d81e442ac157d/assets/portraits/cottingham_engraving.provenance.json). Exact blob match | Eddington 1919 art project | B | Missing record |
| `assets/art/portraits/eddington_engraving.jpg` | ImageGen, [engraving v1 prompt and generated neutral input](https://github.com/nurockplayer/eddington-1919/blob/407581ec637be1235110c68702c76b17eeccb5c0/assets/portraits/eddington_engraving.provenance.json). Exact blob match | Eddington 1919 art project | B | Missing record |
| `assets/art/portraits/kit_engraving.jpg` | Antigravity, prompt and references in A | Eddington 1919 art project / Antigravity | B | Missing record |
| `assets/art/stages/cambridge_study_night.jpg` | Antigravity, prompt and references in A | Eddington 1919 art project / Antigravity | B | Missing record |
| `assets/art/stages/darkroom_bench.jpg` | ImageGen, vignette `02-darkroom-bench`, candidate 1. Same bytes as the bundled vignette | Eddington 1919 art project | B | Missing record |
| `assets/art/stages/darkroom_tray.jpg` | ImageGen from the bench crop, with [prompt and conversion record](../assets/art/stages/darkroom_tray.md) in #715 | Eddington 1919 art project | B, including bench input | Missing record |
| `assets/art/stages/london_press_desk.jpg` | Antigravity, prompt and references in A | Eddington 1919 art project / Antigravity | B | Missing record |
| `assets/art/stages/principe_camp.jpg` | Antigravity, prompt and references in A | Eddington 1919 art project / Antigravity | B | Missing record |
| `assets/art/stages/voyage_chart_table.jpg` | ImageGen, text prompt and JPEG finishing in [#722 record](../assets/art/stages/voyage_chart_table.jpg.md) | Eddington 1919 art project | B | Missing record |
| `assets/art/vignettes/coelostat.jpg` | ImageGen, vignette `01-coelostat`, candidate 2 | Eddington 1919 art project | B | Missing record |
| `assets/art/vignettes/darkroom_bench.jpg` | ImageGen, vignette `02-darkroom-bench`, candidate 1 | Eddington 1919 art project | B | Missing record |
| `assets/art/vignettes/micrometer.jpg` | ImageGen, vignette `04-measuring-micrometer`, candidate 2 | Eddington 1919 art project | B | Missing record |
| `assets/art/vignettes/plate_box_loupe.jpg` | ImageGen, vignette `03-plate-box-holder-loupe`, candidate 2 | Eddington 1919 art project | B | Missing record |
| `assets/art/depth/cambridge-back.png` | Hand-traced and backfilled from `cambridge_study_night.jpg` (A) | Eddington 1919 art project | Original edits, B for underlying plate | Missing record |
| `assets/art/depth/cambridge-back-mid.png` | Hand-traced and backfilled from `cambridge_study_night.jpg` (A) | Eddington 1919 art project | Original edits, B for underlying plate | Missing record |
| `assets/art/depth/cambridge-front-mid.png` | Hand-traced and backfilled from `cambridge_study_night.jpg` (A) | Eddington 1919 art project | Original edits, B for underlying plate | Missing record |
| `assets/art/depth/cambridge-front.png` | Hand-traced study layer with ImageGen Kit figure from the study and Kit portrait, [#727 prompt and compositing](../assets/art/depth/PROVENANCE.md#kit-in-cambridge-frontpng) | Eddington 1919 art project | Original edits, B for figure and inputs | Missing record |
| `assets/art/depth/cambridge-glass.png` | Traced rain mask from `cambridge_study_night.jpg` (A) | Eddington 1919 art project | Original edits, B for underlying plate | Missing record |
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

### Image-generation accounts

Owner confirmed these accounts on 2026-12-01 JST. The Antigravity group covers
the five foundation JPEGs in the trace above and any other Antigravity output.
The Codex ImageGen group covers the ImageGen outputs in the visuals table,
including derived assets that use those outputs as inputs.

| Asset group | Tool | Account and plan |
| --- | --- | --- |
| Antigravity foundation JPEGs and any other Antigravity output | Antigravity `generate_image` | Google AI Pro, paid personal account |
| Codex ImageGen batches and their derived outputs | OpenAI ImageGen in Codex | ChatGPT Pro plan |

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
#606. The PR describes the print treatment. Its raw input and tool are
unrecorded there.
The other inputs are the Codex-generated portraits and plates recorded above.
The same Antigravity walkthrough (`walkthrough.md:36`) records the
Traditional Chinese screenplay rewrite in
[`story_script_zh.gd` at `f4a6e6aa`](https://github.com/nurockplayer/eddington-1919/blob/f4a6e6aaa61b5010555427f7af707fe6f7ddfc81/scripts/v2/story_script_zh.gd).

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
| `locale/en.po` | [#269 English draft](https://github.com/nurockplayer/eddington-1919/pull/269), Codex `gpt-6.1-sol` pilot and DeepSeek Flash full draft via Claude Code | Eddington 1919 localization team with AI assistance | C | Missing record |
| `locale/ja.po` | [#276 Japanese draft](https://github.com/nurockplayer/eddington-1919/pull/276), DeepSeek Flash via Claude Code, then [#279 revisions](https://github.com/nurockplayer/eddington-1919/pull/279) and lead review | Eddington 1919 localization team with AI assistance | C | Missing record |
| `locale/ko.po` | [#277 Korean draft](https://github.com/nurockplayer/eddington-1919/pull/277), DeepSeek Flash via Claude Code, then [#281 revisions](https://github.com/nurockplayer/eddington-1919/pull/281) and lead review | Eddington 1919 localization team with AI assistance | C | Missing record |
| `locale/zh_TW.po` | Project translations from [#585](https://github.com/nurockplayer/eddington-1919/pull/585) and later project edits | Eddington 1919 project | Original | Covered |
| `icudt_godot.dat` | Godot's packaged ICU data, [Godot 4.7.2 third-party record](https://github.com/godotengine/godot/blob/4.7.2-stable/COPYRIGHT.txt) | Unicode, Inc. | Unicode licence. Delivery evidence open (D) | Missing record |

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
credit Claude Opus 5.5.

| Catalog | Job receipt (append `/cmd`) | Claude Code transcript ID |
| --- | --- | --- |
| en | `lw-en-full-20261107-153313` | `05062edd-5ab2-424e-91ca-8455d309b27c` |
| ja | `lw-ja-full-20261107-212810` | `e155dbb1-b257-4375-b51d-66a650363395` |
| ko | `lw-ko-full-20261107-212811` | `edb837af-632a-42d9-9145-6b60123e5070` |

[V2 disables automatic UI translation](../scripts/story.gd#L53-L55).
With en, ja or ko selected, the v2 runtime has four visible lookups in
these catalogs. [The window title](../scripts/l10n.gd#L71-L77) is set at
startup. [Act 3](../scripts/v2/act3_darkroom.gd#L633-L637) displays the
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
later PRs supply the shipped edits, with no model identified for those edits.

## Remaining rights and notices

- **B · Images.** Record the output terms that applied when the images were
  made and the publisher's rights to the outputs and inputs. The cx-exec
  `run.json` receipts for `vis-gen-vignettes-20261128-174204`,
  `vis-gen-cambridge-redraw-20261128-221534`, and
  `v2-7b-kit-20261130-090711` show Codex worker runs, paired with the
  OpenAI ImageGen prompt and asset records. The Antigravity receipts in A
  show a separate image tool. Owner confirmed the accounts and plans in the
  [image-generation account record](#image-generation-accounts); output terms
  and rights to the outputs and inputs still need to be recorded.
  [OpenAI individual terms](https://openai.com/policies/terms-of-use/),
  [OpenAI Services Agreement](https://openai.com/policies/services-agreement/).
- **C · Catalogs.** Record the applicable output terms for the translation
  jobs and the publisher's distribution basis. The tool, model and visible
  strings are recorded above.
- **D · Engine notices.** In release packaging, place Godot 4.7.2's MIT
  `LICENSE.txt` and its bundled `COPYRIGHT.txt` (which includes ICU)
  beside the Windows and Linux executables and under
  `.app/Contents/Resources/` on macOS. Update the Godot entry in
  [`THIRD_PARTY_NOTICES.md`](../THIRD_PARTY_NOTICES.md) to point to those
  files in place of the credits-screen reference. [Godot licensing guide](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html)

