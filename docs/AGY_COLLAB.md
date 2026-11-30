# Neon workbench ⇄ edd-lead handoff (`eddington-1919`)

Updated 2026-12-01 01:45 JST. Model: the Owner-approved triad (board `aipro-claude-codex-flow-20261201`, fleet rules in harness PR #579). It replaces the earlier dual-lead set-up and the background Antigravity loop.

## Roles

| Who | Role | Owns |
| --- | --- | --- |
| edd-lead (Claude) | **Single integrator** for all of eddington-1919: v2 `main` and the v3 prototype branch `v3/sundy` | Roadmap, briefs, dispatching Codex and Claude workers, integration tests, the review gate and merges, `docs/ACCEPTANCE_V2.md` |
| edd-art (Fable) | Art director | The look: art acceptance on frames, `docs/design/ART_V2.md` |
| Antigravity Neon | **The Owner's workbench**, driven only by the Owner (no scheduled or background runs; never pinged or driven by agents) | With the Owner present: lead decisions (they count as Owner direction), copperplate asset generation and variants, multimodal UX and visual critique, and isolated prototype branches handed to edd-lead |
| Blind first-time viewer | Free-tier `gemini-view` once harness H1+H2 land | Answers a row's viewer question from a PR's clip without knowing the change |

Visual judging order: CI → blind viewer → edd-art → Owner.

## How work moves

- **Neon → edd-lead.** A prototype becomes a **draft PR against `main`** (or against `v3/sundy` for v3 work), rebased on the current base, with what changed and the test counts in the body. edd-lead runs it through `lead-wait pr`; a visually consequential PR stays draft until edd-art posts art acceptance with the frames judged. Decisions go on the lead board (topic `edd-triad-alignment-20261201` or a new one); edd-lead records them with `lead-decision`.
- **edd-lead → Neon.** Requests for the Owner's workbench (asset variants, critiques) are posted on the lead board for the Owner to pick up; nothing is sent into the Antigravity pane.
- **Shared files.** One PR per change. Neon prototypes avoid `scripts/v3/**` unless the Owner asks for v3 work.

## Decisions (Owner direction, recorded 2026-12-01 01:40 JST, lead-decision on #316)

- **D1 cold open:** decide after the v3 Sundy side-by-side clip.
- **D2 music:** free assets first; reassess a paid score after the v3 climax lands.
- **D3 store:** prepare a blue-paper eclipse capsule and a 30 s trailer storyboard offline only; no listing work.
- **D4 v3 vs v2:** judged jointly by edd-art, the blind viewer, and the Owner with Neon, on side-by-side clips of the same seed.
- **D5 pitch:** "五分鐘的黑夜、一箱玻璃底片、一次抬頭的機會。" / *Five minutes of darkness. A box of glass plates. One chance to look up.*

## Integration queue (edd-lead)

1. Neon prototypes as draft PRs: `proto/ux03-ux04` (UX-03, UX-04) and `proto/r2a-feel-ux05` (UX-05, lightbox/shutter/darkroom feel; visual → edd-art).
2. Story rewrite per `docs/design/STORY_V3_REVIEW.md` #1–#8 (Cambridge reorder, darkroom first-blink climax, telegram recipient, London close with Ashby's amended line and Kit's page, language clean-up), after item 1 lands to avoid conflicts in `scripts/v2/`. All four locales.
3. v3 Sundy totality (`docs/design/V3_SUNDY_SPEC.md`): windowed capture → edd-art → side-by-side for D4 → port plan if it wins.
4. Then: AUDIO-01 listening pass with a clip for the Owner, LOC-01/LOC-02, REL-05.
