# v3 Sundy totality — scene spec (edd-lead, 2026-12-01 JST)

Independent build on branch `v3/sundy`, approved by the Owner on 2026-12-01 ("edd-lead tries its own re-development: diagnosis first, then one scene side-by-side with v2"). Diagnosis: `/Volumes/KIOXIA/eddington-1919-cache/v3-diagnosis/REPORT.md`. Direction: `docs/research/hook_motivation_2026-12-01.md` §1–3, `docs/playtest/v2_newcomer_blind_2026-12-01.md`, `docs/design/STORY_V3_REVIEW.md` §3.3.

**Ownership.** v3 code lives only in `scripts/v3/**`, `scenes/v3/**`, `shaders/v3/**`, `assets/art/v3/**`, `tests/test_v3_*.gd`. Never edit `scripts/v2/**` (Antigravity's line); reading and preloading v2 or shared code (`scripts/eclipse_sim.gd`, `scripts/settings.gd`, `scripts/plate_render.gd`, `shaders/v2/totality_sky_2d.gdshader`) is fine. Do not change `project.godot`'s main scene. The scene runs on its own: `godot --path . res://scenes/v3/sundy_totality.tscn` (args after `--`: `--seed=<n>`, `--skip-rehearsal`).

## Player-experience target

I take my place beside Cottingham to bring Dyson a plate we can stand behind. I make one practice shutter movement and see exactly what it controls. The light drains from the camp, the birds fall quiet, and I look up with the people beside me as the corona takes over the sky. A gap moves towards the Sun. I choose whether to keep the shutter open through thinning cloud or close it and ready the spare. When daylight returns, I see what my choice left on the glass. A smear or an empty holder is still something honest to report, and a reason to try the same sky again.

Pitch: *Five minutes of darkness. A box of glass plates. One chance to look up.*

## Beats

| # | Beat | World and light | Sound | People | Camera | Player |
|---|---|---|---|---|---|---|
| B0 | Rehearsal (≤60 s, skippable after first play) | Afternoon camp after the rain, cream paper, brown ink | birds, insects off, wind | Cottingham at the clockwork, Eddington at the plate box | camp mid shot, the coelostat and shelter readable | one practice shutter pull, push holder 1 into the slot. ≤4 lines of dialogue (STORY_V3_REVIEW §3.3 samples) |
| B1 | Last partial phase, T−90 → T−10 s, **in the camp view, not a sky box** | light flattens and cools (ink/paper duotone shifts); shadows sharpen; crescent sun-flecks under the shelter; western far layer darkens first | birds thin out | Cottingham counts down; workers on the slope stop work | slow push towards the coelostat | trim the drive (one simple verb) |
| B2 | Second contact, locked 3–5 s | moon shadow sweeps west→east across far, mid, near layers; paper turns blue-grey, ink indigo; Baily's beads, diamond ring as engraved rays | near-silence for 2 s | — | — | none (locked) |
| B3 | Protected look-up, 6–8 s, totality clock paused | corona in white line work, large; stars (Hyades), Venus; 360° warm horizon band | insect dusk chorus, very soft strings | every figure looks up | pull out to the wide: horizon, shelter, ≥2 people, palms, corona in one frame | none |
| B4 | Work, rest of totality (~2 min game time, from the sim) | camp stays visible above a ≤25 %-height instrument strip drawn as brass and wood; cloud gaps from `EclipseSim` | Cottingham calls seconds; shutter and holder sounds always distinct | Eddington's orders; two lines that are not orders ("…the birds stopped." / "Don't watch me, watch the cloud.") | work view | open/close shutter, change holder, trim drive; **hold Look Up** (key + button) to see the wide again while the clock keeps running and nothing is exposed |
| B5 | Third contact | diamond ring burst; light washes back from one side; blue→cream sweep | birds burst up, voices; the theme lands only when the last shutter closes | hats, one kneels, workers cheer | push in, then hold one still composition | close the last shutter |
| B6 | Receipt | the camp in daylight | quiet | Eddington | mid shot | Eddington: "I didn't see the eclipse… I looked up twice. And you? What goes on Kit's page?" — 3 choices, all honest, including "I didn't look up." Then a plate receipt: per holder, what the exposure left (clear stars / thin cloud / smear / empty), derived from the sim samples |

Rules: no airbrush gradients or flat fills — tone is line density and paper colour (ART_V2 carried-over principles). Text over engraving gets its own ground. The totality frame never implies relativity is proven; the scientific payoff belongs to the darkroom.

## Lighting in 2.5D (hook research §3.2)

1. One shared layer shader maps luminance to `mix(ink, paper)`; `ink`/`paper` are globals driven by one `eclipse_t` (day cream/brown → totality blue-grey/indigo, white corona lines → back).
2. Darkening reveals more hatching (tonal art map, ~5 px pitch at 1080, distance-AA to avoid moiré), never multiply-to-black.
3. Moon-shadow mask: large soft-edged ellipse sweeping west→east, applied per depth layer with a delay (far first).
4. Shadow bands on ground/cloth masks at T−15 s and after third contact.
5. Horizon band of warm third ink on the far layer, lit during totality; the panorama is 2–2.5× screen width so a slow pan shows glow all round.
6. Camera2D with per-layer parallax for the push/pull; foreground palms slide out fast, sky nearly still.
7. Birds as GPUParticles2D silhouettes; figures switch between two poses (working / looking up).

## Art

Batch 1 (generated, provenance beside each file in `assets/art/v3/`): a wide Sundy panorama with blank paper sky (the sky is the shader's), split into far / mid / near layers, and a figure sheet (Eddington, Cottingham, three Roça Sundy workers; working and looking-up poses). Until it lands, use `assets/art/stages/principe_camp.jpg` and `assets/art/plates/sundy_arrival.jpg` as placeholders.

## Done (worker)

- Scene runs from B0 to B6 headless on seeds 77 and one clear-gap seed: `tests/test_v3_sundy.gd` checks beat order, the first look-up pauses the totality clock and later ones do not, nothing is exposed while looking up, the receipt matches the sim's per-holder samples, and the Kit's-page choice is stored.
- `tools/v3_capture/` captures 1080p frames at T−60, T−10, T0+1, T0+3, mid-totality work view, held look-up, third contact −1/+1/+3 s and the receipt, plus a continuous 1080p60 clip of T−90 → receipt. Captures run windowed only when `heavy-window` allows GPU work.

## Art acceptance (edd-art)

- T−60 vs T−10: the camp's light has visibly changed before totality.
- T0+3: one frame holds horizon, shelter, ≥2 people looking up, and the corona.
- Work view: instrument strip ≤25 % of height, camp still readable above it.
- Third contact: light visibly advances from one side; ≥3 figures react within 1 s.
- No airbrush gradients or flat fills anywhere.

## Comparison (Owner)

Same seed, v2 station vs v3 Sundy: a short playable build plus continuous recordings. Unbriefed players alternate order; watch the first unaided action and the decision at the gap; ask what they saw on the plate and which eclipse they want to play again. v3 moves on when the Owner prefers it and a newcomer can explain what their exposure decision did.
