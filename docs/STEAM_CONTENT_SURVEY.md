# Steam Content Survey draft for v2.0.0

## Pre-generated AI content

> The v2 build's pre-generated visual content and the generation tool named by
> each provenance record are:
>
> | Shipped asset | Tool |
> | --- | --- |
> | `assets/art/plates/burlington_house.jpg`, `assets/art/plates/cambridge_exterior.jpg`, `assets/art/plates/cambridge_tribunal.jpg`, `assets/art/plates/cargo_steamer.jpg`, `assets/art/plates/sundy_arrival.jpg`, `assets/art/plates/title_totality.jpg` | OpenAI ImageGen in Codex |
> | `assets/art/portraits/cottingham_engraving.jpg`, `eddington_engraving.jpg` | OpenAI ImageGen in Codex |
> | `assets/art/stages/darkroom_bench.jpg`, `assets/art/stages/darkroom_tray.jpg`, `assets/art/stages/voyage_chart_table.jpg` | OpenAI ImageGen in Codex |
> | `assets/art/vignettes/coelostat.jpg`, `assets/art/vignettes/darkroom_bench.jpg`, `assets/art/vignettes/micrometer.jpg`, `assets/art/vignettes/plate_box_loupe.jpg` | OpenAI ImageGen in Codex |
> | `assets/art/portraits/ashby_engraving.jpg`, `assets/art/stages/cambridge_study_night.jpg`, `assets/art/stages/principe_camp.jpg`, `assets/art/stages/london_press_desk.jpg` | Antigravity `generate_image` |
> | `assets/art/stages/principe_camp_arrival.jpg` | OpenAI Images API; built-in OpenAI ImageGen restoration |
> | `assets/art/stages/principe_camp_debrief.jpg` | OpenAI `openai-image edit` |
> | `assets/art/plates/funchal-v1.jpg`, `assets/art/plates/principe_santo_antonio-v1.jpg` | OpenAI ImageGen |
> | `assets/art/portraits/kit_engraving.jpg`, `assets/art/depth/cambridge-front.png` (Kit figure), `assets/art/plates/sobral_square.jpg` | OpenAI Images API |
>
> The Kit dialogue portrait and Cambridge study foreground figure were both
> generated with the OpenAI Images API; neither is attributed to Codex ImageGen
> or Antigravity. The Cambridge depth layers derive from the Antigravity study
> backdrop, while `cambridge-front.png` also contains the API-generated Kit
> figure. Other depth layers derive from their source illustrations. The
> [rights inventory](ASSET_RIGHTS_V2.md#visuals) links each shipped path to its
> source record, including bundled vignettes and derived layers.
>
> We used Antigravity to assist with the Traditional Chinese screenplay
> rewrite and Claude Fable 5.2 through Claude Code to assist with a later
> revision of the title subtitle, Cambridge dialogue, darkroom and measurement
> text, and telegram dialogue. For the English, Japanese, and Korean localization catalogs,
> which supply the window title and three Act 3 evidence choices, we used
> DeepSeek Flash through Claude Code. The English catalog also draws on a
> Codex translation pilot using `gpt-6.1-sol`. Claude Opus 5.5 assisted
> with Japanese and Korean review revisions.
>
> Claude Opus 5.5 through Claude Code assisted with composing the Cambridge
> rain, departure motif and coda cues, and Codex assisted with the departure
> promise cue. The cues were rendered from fixed note data with instrument
> samples and project synthesis.

## Live-generated AI content

> No. The game uses fixed assets and game simulation code during play.
> It does not invoke a generative AI model or service at runtime.

## Before submission

Resolve the [open rights questions](ASSET_RIGHTS_V2.md#remaining-rights-and-notices)
before submission. This draft has not been submitted.
[Steamworks Content Survey guidance](https://partner.steamgames.com/doc/gettingstarted/contentsurvey)
