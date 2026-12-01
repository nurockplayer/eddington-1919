# v2 acceptance

Baseline: v2.0.0 2.5D copperplate at `0b7a03acc46cbb7ebd3c8fff7f1ee324ae41c495`, with [GameRoot as the entry point](../project.godot#L8-L15). Steam first, macOS and Windows required, Linux export tracked as an additional target, no consoles. Required languages are English (en), Japanese (ja), Traditional Chinese (zh-TW, `zh_TW` in Godot), and Korean (ko). Use the [Steam Hardware & Software Survey](https://store.steampowered.com/hwsurvey/) to choose baseline test machines.

Use the row IDs in PRs. `pass` means the cited run or code establishes the stated check. `fail` means the evidence shows a missing or broken requirement. `unknown` means the check still needs evidence. Headless results below are from [all-suites on the baseline commit](https://github.com/nurockplayer/eddington-1919/actions/runs/46299156850).

## Story/flow

| ID | Acceptance check | Status | Evidence |
| --- | --- | --- | --- |
| STORY-01 | From Start Journey, play Cambridge → voyage → Príncipe → darkroom → London. A spoiled exposure can still end with the no-results telegram and the London epilogue. | pass | [`test_v2_e2e.gd`, title-to-London route](../tests/test_v2_e2e.gd#L22-L102), 38 checks, 0 failures. |
| STORY-02 | The slice suite verifies Cambridge tracing alignment, a usable eclipse exposure, holder exchange, and inclusion of a plate reading in the combined result. | pass | [`test_v2_slice.gd::_test_full_scene_boot_and_flow`](../tests/test_v2_slice.gd#L70-L164), suite total 625 checks, 0 failures. |
| STORY-03 | From London, both replay buttons lead back to Príncipe. Same Sky reuses the run seed and New Sky changes it. Return to Title opens the title screen. | pass | [Epilogue actions, `act3_darkroom.gd:645`](../scripts/v2/act3_darkroom.gd#L645-L648) and [connections, seed selection, and transitions, `game_root.gd:135`](../scripts/v2/game_root.gd#L135-L170). |

## Visual

| ID | Acceptance check and judge | Status |
| --- | --- | --- |
| VIS-01 | edd-art judges copperplate consistency and 2.5D depth in motion across the title, Cambridge, voyage, Príncipe, darkroom, and London. | pass ([art log v10](design/ART_V2.md), 2026-11-30 10:21 JST: whole game judged on 1080/720 stills and a 1080p60 walkthrough of main ca070f27, plus a confirm capture of 839bee21; PRs 714–728) |
| VIS-02 | edd-art judges whether eclipse contact and cloud changes, the instrument markings, and the darkroom's plate details are readable against the copperplate scenes during play. | pass ([art log v09](design/ART_V2.md), 2026-11-30 08:40 JST: station, instruments and darkroom judged on 1080p60 clips of merged main 9f2d6fd2; PRs 715, 716, 719) |

## Audio

| ID | Acceptance check | Status | Evidence |
| --- | --- | --- | --- |
| AUDIO-01 | Listen through Cambridge, second contact, active totality, and London. The rain and score give way to the second-contact hush, then the active-totality and London cues. Shutter, plate change, and telegraph sounds are distinct. | pass | [Mood transitions, `audio_director.gd:80`](../scripts/v2/audio_director.gd#L80-L133), [shutter and plate foley, `desk_eclipse_station.gd:359`](../scripts/v2/desk_eclipse_station.gd#L359-L376), and [telegraph, `act3_darkroom.gd:598`](../scripts/v2/act3_darkroom.gd#L598-L601) are wired. Owner listened 2026-12-02 07:52 JST and passed it — 38.2 s Master-bus route clip at commit `77e36388` (`/Volumes/KIOXIA/eddington-1919-cache/clips/v2-audio01-route-77e3638880fb6e8e9d5fbb523ec108b64a9f63c9.m4a`), lead-decision on #811. |
| AUDIO-02 | Master, Music, and SFX sliders each change their own bus, mute it at zero, and retain their value after relaunch. | pass | [Slider callbacks, `game_root.gd:238`](../scripts/v2/game_root.gd#L238-L247), [settings load and save, `settings.gd:74`](../scripts/settings.gd#L74-L115), and [bus updates and persistence, `settings.gd:139`](../scripts/settings.gd#L139-L170). |

## UX/settings

| ID | Acceptance check | Status | Evidence |
| --- | --- | --- | --- |
| UX-01 | Open Settings and Historical Notes from the title and pause menu. Esc pauses an act, dismisses the open panel, and resumes play when the pause menu is open. The pause menu returns to title. | pass | [Title callbacks, `game_root.gd:67`](../scripts/v2/game_root.gd#L67-L79) and [pause and modal handlers, `game_root.gd:167`](../scripts/v2/game_root.gd#L167-L235). [`test_v2_slice.gd`](../tests/test_v2_slice.gd#L88-L101) also checks title Notes open and close. |
| UX-02 | Quit from title, pause, or the window close button. Each path drains audio and exits. | pass | [Title Quit connection, `game_root.gd:79`](../scripts/v2/game_root.gd#L79), [window close and quit handler, `game_root.gd:173`](../scripts/v2/game_root.gd#L173-L180), and [pause Quit, `game_root.gd:235`](../scripts/v2/game_root.gd#L235). |
| UX-03 | Reach Príncipe from Cambridge, quit and relaunch, then Continue at the checkpoint with the earlier prediction preserved. | pass | Three fresh processes save the Príncipe checkpoint, resume the same prediction, route, and sky seed, and confirm Continue is gone after finishing in London. [`test_v2_relaunch.sh`](../tools/test_v2_relaunch.sh) |
| UX-04 | From in-game Settings, choose a resolution and switch between windowed and fullscreen. Relaunch and verify the choices are retained. | pass | [`test_v2_relaunch.sh`](../tools/test_v2_relaunch.sh) checks saved selections with a hidden Godot Window. On a host with a display, run `tachi-run --heavy --host --est 10m -- /bin/bash tools/test_v2_windowed_relaunch.sh` after import. [The windowed check](../tools/test_v2_windowed_relaunch.sh) passed on macOS at `6e272032` on 2026-12-01 10:53 JST (1 passed, 0 failures). DisplayServer reported fullscreen and then windowed 1280 × 720 after the pause-menu Settings changes, and windowed 1280 × 720 again after relaunch. Removing the startup `apply_video()` call made the relaunch assertion fail at 1152 × 648. |
| UX-05 | Complete the route with a physical keyboard and mouse, including dialogue choices, lightbox manipulation, shutter, plate exchange, darkroom measurement, and telegram. | unknown | [`test_v2_e2e.gd:39`](../tests/test_v2_e2e.gd#L39-L96) drives key events and button callbacks on the no-results route. A physical-input run through a measurable plate is pending. |

## Localization

| ID | Acceptance check | Status | Evidence |
| --- | --- | --- | --- |
| LOC-01 | Select en, ja, zh-TW, and ko from in-game Settings and verify the selection survives relaunch. | pass | [`tools/test_v2_language.sh`](../tools/test_v2_language.sh) exercises the real Settings UI in each locale, checks visible text changes in place, and verifies persistence across four fresh-process relaunches (38 checks per locale); reverting the save makes the test fail. The test runs as its own step in the CI [`suites` job](../.github/workflows/all-suites.yml#L20-L41). Merged in #759 on 2026-12-01 09:56 JST. |
| LOC-02 | Play title to London in each required language. Menus, dialogue and choices, instruments, Notes, and epilogue use the selected language with no missing glyphs or clipped text. | pass | Merged fixes: [#786](https://github.com/nurockplayer/eddington-1919/pull/786) (serif glyph coverage; [edd-art acceptance](https://github.com/nurockplayer/eddington-1919/pull/786#issuecomment-7302414750)), [#787](https://github.com/nurockplayer/eddington-1919/pull/787) (voyage overflow; [edd-art acceptance](https://github.com/nurockplayer/eddington-1919/pull/787#issuecomment-7302415189)), [#795](https://github.com/nurockplayer/eddington-1919/pull/795) (minors; [edd-art acceptance](https://github.com/nurockplayer/eddington-1919/pull/795#issuecomment-7304159024)), [#798](https://github.com/nurockplayer/eddington-1919/pull/798) (zh-TW serif regenerated for 喘), and [#803](https://github.com/nurockplayer/eddington-1919/pull/803) (three clipped lines fixed). The director’s [656-frame route review](https://github.com/nurockplayer/eddington-1919/pull/801#issuecomment-7306448806) on `0c5ca71a` found three clips; the [672-frame recapture](https://github.com/nurockplayer/eddington-1919/pull/803#issuecomment-7307305226) on `c28fcb49` passed with no clips or tofu. The four-locale route matrix also passes with zero missing glyphs ([matrix step](../tools/test_v2_locale_matrix.sh)). |

## Steam/release

| ID | Acceptance check | Status | Evidence |
| --- | --- | --- | --- |
| REL-01 | On each target OS, unpack the v2 release export, launch it, and reach the title and Cambridge without startup errors. Check macOS, Windows, and the additional Linux build. | pass | Package smoke exports, unpacks, and launches the release ZIPs. The [Windows](../.github/workflows/package-smoke.yml#L69-L124), [Linux](../.github/workflows/package-smoke.yml#L144-L217), and [macOS](../.github/workflows/package-smoke.yml#L219-L293) jobs assert that title and then Cambridge were reached and reject startup errors in the logs. All three passed in [run 46306786681](https://github.com/nurockplayer/eddington-1919/actions/runs/46306786681). |
| REL-02 | Install the macOS release from Steam on a clean Mac and reach the title with a 64-bit, Apple-notarized app and without a Gatekeeper bypass. | fail | The [current macOS preset, `export_presets.cfg:26`](../export_presets.cfg#L26-L27) disables notarization. [Valve's macOS requirements](https://partner.steamgames.com/doc/store/application/platforms#macos). |
| REL-03 | Play Cambridge, active totality, and darkroom on Windows hardware selected from the Steam survey. Record frame rates and settings against the documented targets of 60 fps at 1080p on recommended hardware and 30 fps at 720p on minimum hardware. | unknown | [`SYSTEM_REQUIREMENTS.md:11`](SYSTEM_REQUIREMENTS.md#L11-L19) supplies the targets. The [headless package workflow](../.github/workflows/package-smoke.yml#L3-L6) has no GPU performance measurement. |
| REL-04 | Run `python3 -I tools/audio_provenance.py`. It exits zero after matching shipped audio, fonts, and runtime synthesis to their provenance records. | pass | [`test_audio_provenance.py:30`](../tools/test_audio_provenance.py#L30-L35) ran the command in CI. The job reported 8 audio files, 9 fonts, and 13 synthesis entry points. |
| REL-05 | Review the release build from title to London against the asset source and rights records. Confirm generated content that appears in play is accounted for in the Steam Content Survey. | pass | On 2026-12-01 JST, the macOS export and Linux release-pack checks passed at `ce9a78fc8ffe0f45105d9172a60ca2f2515173f7`. The packaged macOS app passed the verbose headless boot comparison. The release template omits standalone `--script` support, so the zh_TW usable-plate visual review used the exact packaged source commit. The 20 frames, image-to-provenance and Steam survey table, and Cambridge rights-citation finding are in `/Volumes/KIOXIA/eddington-1919-cache/rel05-review-2026-12-01/` (`index.md`). The Linux check covered 52 media paths and matched the three replacement hashes. Lead review of the 20 source frames against visual-rights.md on 2026-12-01 JST found every visible generated image accounted for; Cambridge derivative citations reconciled in this PR. |
| REL-06 | The Owner confirms Steam Direct onboarding and an App ID. On the Steam candidate, install and launch every listed OS depot from Steam and confirm the store and build reviews are approved and the Coming Soon requirement is met. The store lists the four required interface languages. | unknown | The [repo's depot instructions](store/STEAM_DEPOTS.md#2-depots-and-launch-options) describe configuration. The baseline provides no v2 Steam install or approval receipt. [Valve's onboarding](https://partner.steamgames.com/doc/gettingstarted/onboarding) and [release checklists](https://partner.steamgames.com/doc/store/releasing). |

## Gaps

1. **Steamworks and scheduling (REL-06).** Onboarding, App ID, store and build approvals, and the Coming Soon period still need Owner confirmation.
3. **macOS distribution (REL-02).** The v2 export preset disables notarization for a required launch platform.
6. **Hardware and input checks (REL-03, UX-05).** A v2 playthrough on survey hardware with physical input is pending.
7. **Art sign-off (VIS-01, VIS-02).** The visual review belongs to edd-art.
