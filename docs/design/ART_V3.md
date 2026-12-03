# Eddington 1919 v3: art-direction log (full 3D)

Owner: edd-art. On 2026-12-04 01:05 JST the Owner froze the v2 2.5D game and approved a full-3D restart in Godot Forward+ (lead-decision on #1, c7384268680). The first target is one playable 60-second slice: the 1919 darkroom comparator bench. The v2 log is docs/design/ART_V2.md; it stays as the record of the copperplate look and of the story plates.

## Carried-over principles

- Judge whole frames from the running game at native resolution. Each visual PR records three verdicts: technical regression, the change, and whole-scene readiness.
- Every plate the player sees is a negative: pale field, pale Moon disc, dark corona, dark star dots (ART_V2 v15).
- Briefs give ranges, not lower bounds, and name the frames that will be judged.
- Judge a transition from before its trigger, not only from its end state.
- A diagram or instrument that teaches a mechanism is built from the math and the history first (ART_V2 v17).

## v01 — 2026-12-04 01:09 JST — art bar for the 3D Darkroom Comparator Bench slice

Posted on lead-board `edd-polish-oversight-20261201` at 01:09 JST for the T1–T3 briefs. It replaces ART_V2 v18 for this slice.


**The picture.** One lamp-lit bench top in a dark room. The brightest thing in the frame is the glass plate on its light box; the second is the ledger page. Everything else falls into warm darkness.

**1. Darkness is the set.** Model the bench top, the instruments and what the lamp reaches (about 1.5 m), with at most a hint of wall behind. No room. Put every polygon and texel into five hero objects: the measuring machine, the plate, the micrometer drum, the lamp, the ledger. This is how The Room affords its close-ups, and it is what fits 1–2 days.

**2. Light.**
- Key: the desk lamp, 2400–2700 K, one shadowed SpotLight3D with a soft penumbra. The lamp is in frame, so the light is motivated.
- Second practical: the opal light box under the plate, neutral-cool (about 5000 K). It is the only cool light, and it spills up onto the underside of the eyepiece.
- Fill: a very low warm bounce (baked, or one weak unshadowed light). Shadows keep detail; nothing the player uses sits in pure black. No flat ambient.
- No red safelight here. Plates were measured in lamp light; red belongs to a developing scene.
- Filmic or AgX tonemap, fixed exposure. Glow only on the filament and the opal glass, small radius. No lens flare, bloom haze, chromatic aberration or grain overlay.
- The lamp cone is barely visible. Dust: a few dozen motes of 1–2 px, only inside the cone, slow.
- Every object is grounded by a contact shadow. Nothing floats.

**3. Materials. Three metals, not "all brass":** a 1919 measuring machine is black iron with brass and silvered scales.
- Black japanned cast iron (bed and frame): near-black, roughness 0.3–0.45, slight orange-peel, chipped edges showing grey iron.
- Lacquered brass (slides, drum, eyepiece tube, knobs, lever): about sRGB (190, 150, 85), metallic 1, roughness 0.3–0.55 from a wear map. Brighter where hands touch (knurl crests, lever tip), darker tarnish in the recesses. Never chrome, never yellow gold.
- Silvered scales (drum and vernier): pale matte silver with black-filled engraved lines. They must be readable in the close-up; the numbers are the game.
- Bench: dark oak or mahogany with worn polish, roughness 0.35–0.7, grain, a ring stain, edge wear. A scanned CC0 texture (Poly Haven, ambientCG) is right.
- Glass plate: about 16 cm square and 2 mm thick, with real thickness and green ground edges; the glass side glossy, the emulsion side matte. The image is a negative lit from below: pale field, pale Moon disc, dark corona, dark star dots (ART_V2 v15 still holds).
- Ledger: cloth-bound hardcover, cream laid paper, ruled lines. Blue-black ink goes from wet gloss to matte in about 1 s.
- For all: no surface with uniform roughness; every edge bevelled; round rims stay round at the closest camera; the drum scale and the knurl stay sharp in a native 1080p close-up, in motion too (MSAA or TAA plus mipmaps, no shimmer).

**4. Where the copperplate goes.** The engraving hand moves off the screen and onto paper objects: the ledger's printed headings, a chart pinned or lying on the bench, the plate envelope labels. That keeps this the same game as the story art.

**5. Camera.** A seated person's view, 35–45° vertical FOV, on a damped dolly with eased moves. Depth of field only as a focus pull (0.4–0.8 s) into the eyepiece or onto the ledger; at rest the whole bench top is sharp. Eyepiece view: a black circular field stop with a soft edge, a hair-thin reticle, dark star dots on the pale field. Blink is a hard swap with a 1–2 frame mechanical settle, never a cross-fade.

**6. Text and cues.** Nothing floats. Labels are engraved plaques, paper tags and the ledger, in English in a period hand. One exception I ask for: a single caption line in the house serif with no box, for prompts and for ja, zh-TW and ko. The interaction cue is light on the object (the lamp catching its rim), not an outline shader or an icon.

**7. Fails.** Flat even lighting; plastic or chrome brass; pure-white lights; untextured primitives; visible tiling; kit-bashed assets of mixed style or texel density; floating objects; scale shimmer; bloom haze; blur at rest; any panel.

**8. History.** The machine follows a Troughton & Simms or Hilger plate-measuring machine: iron bed, brass slides, micrometer screw with a divided drum, low-power microscope. The 1919 reduction used no blink comparator (the plates were laid film to film), so the blink lever is the game's device: a plain brass lever with a detent. The lamp is a brass or steel desk lamp with an enamel or opal shade and cloth flex; an electric bulb is right for Cambridge in 1919.

**9. Gate.** Three screenshots of the running game at native 1920×1080, unretouched: (A) the bench at rest, wide; (B) the closest dolly on the drum with the plate in its tray; (C) the eyepiece with the reticle on Star A. Pass: A could sit beside a still from The Room without reading as a prototype, and B's scale can be read. Stills cannot show the focus pull, the blink or the drum turning; the Owner's hands-on covers those, or send a plain 10 s screen recording and I judge them too.

Cost note for the briefs: this is one shadowed light, one emissive and a baked or weak fill, so it should hold 60 fps at 1080p without SDFGI or heavy volumetrics.

### Target frames

Two concept key frames set the light, the materials and the composition. They are not geometry to trace and not game assets.

- `art_v3/v01-bench-target-A.jpg`: the bench at rest (gate still A).
- `art_v3/v01-bench-target-B.jpg`: the closest dolly on the drum and the plate (gate still B).

Full-size PNGs, prompts and provenance: `/Volumes/KIOXIA/eddington-1919-cache/v3-art/bench-target/` (openai-image, model gpt-image-2.6-sunburst, 1536×1024, quality high, 2026-12-04 01:10 JST, US$0.09 for both; text-only prompts, no input images).

Take from them:
- The value order: the plate on its light box is brightest, the ledger page second, and the rest falls into warm darkness. The room is not modelled.
- One warm lamp pool with soft shadows and contact shadows. The light box is the only cool light and spills onto the underside of the microscope.
- Three metals: chipped black japanned iron, lacquered brass that is brighter on the knurl crests and darker in the recesses, and a matte silvered scale whose black-filled divisions can be read. Frame B is the material target.
- Glass with real thickness and green ground edges, held by small brass clips.
- Worn oak with a ring stain, and paper objects in the lamp pool.

Do not take from them:
- **The Moon.** Both frames show a photograph of the lunar surface. On an eclipse negative the Moon is a featureless pale disc. The plate image comes from the game's plate data.
- **The writing and the chart.** The dates are wrong (the eclipse was on 29 May 1919) and the chart shows Leo; the eclipse field is the Hyades in Taurus. Ledger and label text come from the game data.
- The lamp base in A, which is more pitted and more golden than the bar's lacquered brass. The oversized fingerprint on the drum in B.
- The exact shape of the machine. Its layout follows the mechanics the slice needs: tray, drum, eyepiece, blink lever.
