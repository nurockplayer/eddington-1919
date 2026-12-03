# Eddington 1919 v2: art-direction log

Owner: edd-art. v2.0.0 (the 2.5D copperplate rewrite) became main on 2026-11-30. The legacy log, docs/design/SLICE_PRINCIPE.md, survives only in tag `legacy-v1`. Only the principles below carry over.

## Carried-over principles

- Judge whole real-rendered frames at native resolution. Each visual PR records three verdicts: technical regression, the change, and whole-scene readiness.
- An engraved line has a pitch of about 4–6 px at 1080p. Hatching gives tone; flat fills and soft airbrush gradients do not belong in an engraved plate.
- Briefs give ranges, not lower bounds, and name the frames that will be judged.
- Any PR that touches the sky pass captures clear, thin-cloud and thick-cloud frames in its first capture list.
- Judge a transition from before its trigger, not only from its end state.

## v01 — 2026-11-30 04:35 JST — first v2 survey (origin/main 4944f814)

Frames: 82 windowed GPU frames: en 1920×1080 and 1280×720, 39 each; zh-TW and ja title and dialogue at 1080. Index at `/Volumes/KIOXIA/eddington-1919-cache/director/accept/v2-survey/4944f81452aadee35b30c40f5fe4bdc7a3b35612/index.md`.

### Verdict

v2 is a real step up. The illustrated scenes look like one copperplate book: the title, the Cambridge study, the Príncipe camp, the darkroom bench and the London desk. Their engraved backdrops are strong, and the portraits and the cream dialogue bar sit well over them. The look falls apart at the moments the game is about, though. The eclipse station, the lightbox and the darkroom plate are drawn as flat app UI or soft photographic gradients, not engravings. The totality frame, the game's climax, is nearly blank. **VIS-01 fails and VIS-02 fails.**

| Scene | Readiness | Why |
|---|---|---|
| Title | accepted | Engraved totality, the hut and the observers in one plate; typography balanced. |
| Cambridge study | accepted | Rain, lamp pool and drawers are all engraved. Minor: Kit is talked to but never seen in the room. |
| Historical notes | accepted | Paper card with an engraved vignette. |
| Lightbox (desk_lightbox) | not accepted | Vector dots on a flat cream rectangle in a black void. No glass, no light table, no engraved frame. |
| Voyage cards | not accepted | Good engravings, but they float on pure black. Frame size changes between cards, and the card-1 image is an observatory dome under a caption about the tribunal at the Cambridge Guildhall. |
| Príncipe camp | accepted | Hut, coelostat and plantation in one consistent plate. |
| Eclipse station | **not accepted** | The sky is a soft grey or blue airbrush gradient with a smooth vector crescent. At totality (frame 24) the moon and corona are almost invisible. The corona while exposing is a white glow, and the diamond ring is a four-point lens-flare cross. The console is dark app panels. Nothing here is engraved, and it is the climax. |
| Darkroom tray | partial | The engraved red-light bench is good. The plate floats in a UI box above it and shows a positive (bright stars, black moon). A developed glass negative is the reverse. |
| Measurement desk / telegram | partial | Plain cream app layout. The plate is again a positive. Usable, but not of the same book. |
| London epilogue | accepted (minor) | Warm engraved desk with the plate, cup and two chairs. The info cards cover the top third of the art. |

Images (1280 px JPEG): `art_v2/v01-*.jpg`, covering the title, Cambridge, lightbox, voyage 1, camp, the station before, at totality, exposing and at the diamond ring, the darkroom developed plate, the measurement desk, and London.

Not judged yet: 2.5D depth *in motion* (VIS-01 asks for it). It needs a walkthrough clip, not stills.

### Ranked visual backlog

1. **V2-1 Eclipse station sky (VIS-02, VIS-01).** Engrave the station sky through the whole eclipse: hatched sky tone, an engraved crescent and limb, corona streamers in line work as good as the title plate, readable stars, Baily's beads and the diamond ring as engraved rays (no lens-flare cross), and cloud as hatched masses. Totality must read at a glance.
2. **V2-2 Developed plate reads as a glass negative (VIS-02).** The darkroom tray, the measurement desk and the plate thumbnails show the plate as a negative: dark star images and a dark corona on clear grey glass. The plate sits in the tray as an object, not in a floating UI box.
3. **V2-3 Lightbox as an object (VIS-01).** The tracing and the plate lie on a lit glass table with an engraved wooden frame, inside the study rather than on a black void.
4. **V2-4 Station console in the engraved idiom (VIS-01).** The three instrument panels read as brass and wood instruments: engraved plates, dial faces and slot rails, not flat app rectangles.
5. **V2-5 Voyage card ground (VIS-01).** Lay the cards on an engraved ground (a chart table or paper) instead of black, keep one card frame size, and match the card-1 image to its caption.
6. **V2-6 Measurement desk and telegram form (VIS-01).** Paper-and-brass instrument layout consistent with the notes card.
7. **V2-7 Minor.** Kit seen in the study, and the London info cards not covering a third of the art.

Outside art (passed to edd-lead): every locale run rendered zh-TW. The en, ja and zh-TW frames are identical. The telegram evidence lines mix English and Chinese.

Dispatched 2026-11-30: V2-1, V2-2 and V2-3. Rows V2-5 and V2-6 wait until the scripts/v2 split is confirmed, because the captions and layout may live in files Antigravity is editing.

## v02 — 2026-11-30 06:01 JST — V2-3 lightbox accepted (#714 at 5164981d)

Round 1 (d880882d) put the study around the view and the view in a case, but it was not accepted. The heading was lost on the drawers, the wood was airbrushed, the glass was flat, and the room crop showed the lightbox twice. fu1 fixed all four. The heading now sits on a dark label, the wood is hatched, and the glass has a lit centre and a bevel. **desk_lightbox is accepted.** One minor item is left: the magnifier rim is still a smooth gradient.

Images: `art_v2/v02-lightbox-01-unaligned.jpg`, `art_v2/v02-lightbox-04-magnifier.jpg`.

Lesson for later briefs: any title or status text placed over an engraved backdrop needs its own ground (a label, a plate or a band). Text set straight on hatching is unreadable at 720.

## v03 — 2026-11-30 06:14 JST — V2-1 station sky accepted (#716 at b6b8a993)

Round 1 (1e4a415/14fd4c01) got the corona right, with line-work streamers at title-plate quality. It failed on moiré (per-pixel stripes beating against the grid), on a daylight crescent that nearly vanished, and on capture gaps. fu1 fixed all of them. The ruling is anti-aliased, at about 5.3 px pitch at 1080 and 3.5 px at 720, and the crescent is now paper-white with a crisp limb. **The station sky is accepted.** The station as a whole is not, because its console is still flat app panels (V2-4).

Frames 24 and 27 look dim because the sim has 0.93 and 0.96 cloud at those moments. Judge sky frames against the index's cloud column, not by eye alone. Still to judge: a diamond ring seen through a clear gap, in the motion clips.

Images: `art_v2/v03-sky-21-before.jpg`, `art_v2/v03-sky-31-clear.jpg`.

Lesson: line-based engraving in a shader needs distance-based AA. Per-pixel sine stripes alias into moiré at every resolution.

## v04 — 2026-11-30 06:17 JST — V2-2 darkroom plate accepted (#715 at d569ee55)

There were three rounds:
- **Round 1 (ad380a57):** the plate was a correct negative on the desk, but in the tray it was a small pink sticker, and the ×2 zoom showed a black band.
- **fu1 (cea90dad):** the zoom, the heading and the plate size were fixed, but zooming the bench crop upscaled the engraving into pixel blocks, and the plate floated above the tray.
- **fu2:** a new tray engraving at native resolution (generated, with provenance in `assets/art/stages/darkroom_tray.md`). The plate lies under the developer, behind the near rim.

**act3_darkroom is accepted.** One minor item is left: coarser emulsion grain at 720.

Images: `art_v2/v04-tray-32-developed.jpg`, `art_v2/v04-desk-34-reading.jpg`.

Lesson: never zoom into a crop of an existing engraving to frame closer. Ask for a new plate at native resolution.

## v05 — 2026-11-30 06:30 JST — 2.5D depth in motion (VIS-01), from the v2-motion clips (dd30d52d)

Clips: `/Volumes/KIOXIA/eddington-1919-cache/director/accept/v2-motion/dd30d52db1c25f22bf7202671a4d0a1989249ace/index.md` (seven scenes, 1080p60). To judge depth I took absolute-difference images between two moments of the same clip, a few seconds apart while the pointer swept the scene. Bright edges mean that part of the image moved.

| Scene | Motion | Verdict |
|---|---|---|
| Title | Nothing moves in 7 s: the difference image is empty. | **Static.** It reads as a still poster, not a 2.5D plate. |
| Cambridge | Only the lamp, the lightbox top and the hotspot labels move while the pointer sweeps. The room, window and drawers are fixed. Rain animates. | Weak. Depth is barely felt. |
| Voyage | Page turns only. | Expected for cards. |
| Príncipe | The foreground foliage band moves clearly against the hut and the palms: real layered parallax. | **Good.** This is the target. |
| London | The whole image drifts slightly, with the desk a little more than the window. | Mild, but present. |
| Station, darkroom | Recorded on main before #716 and #715, so not judged here. | Re-record after merge. |

**VIS-01 depth in motion fails for now.** Príncipe proves the technique works. The title and Cambridge need the same treatment.

New backlog row **V2-8: depth layers for the title and Cambridge.** Split each engraving into 3–4 depth layers (foreground, mid, back, sky or window), add subtle pointer parallax like Príncipe's, and add slow idle life on the title: corona shimmer and drifting cloud.

Images: `art_v2/v05-diff-principe.jpg`, `art_v2/v05-diff-cambridge.jpg`, `art_v2/v05-diff-title.jpg`.

## v06 — 2026-11-30 06:35 JST — V2-4 station console accepted (#719 at 3846a6fd, stacked on #716)

Accepted in one round. The console now has an engraved brass vernier, a shutter clock and lever, and eight numbered wooden dark-slides in a rack. The cards sit on paper grounds, and everything reads at 720. **desk_eclipse_station is accepted.** Minor items left: hatching on the bench wood, and more emphasis on the current holder.

**VIS-02 status:** the eclipse (#716), the instruments (#719) and the darkroom plate (#715) are all accepted. I will set the row to pass in a PR once those three are on main.

Image: `art_v2/v06-station-25-exposing.jpg`.

## v07 — 2026-11-30 07:11 JST — V2-7a London (#720 at 7bbeeb34) and V2-5a voyage (#722 at a72010e8) accepted

- **London:** the two cards were merged into one top band, so the plate, cup, chairs and window read again. Accepted as an improvement. A follow-up (fu2) is running to make the cards a newspaper cutting and a ledger slip rather than flat panels.
- **Voyage:** the cards now lie on an engraved Atlantic chart with a compass and dividers, in one fixed frame. Card 1 is a new tribunal engraving that matches its caption (provenance in `assets/art/plates/cambridge_tribunal.jpg.md`). **interlude_voyage is accepted.** One minor item waits for the scripts/v2 split: the two captions overlap during the cross-fade.

Images: `art_v2/v07-voyage-01.jpg`, `art_v2/v07-london-38.jpg`.

Backlog now: V2-6 (measurement desk and telegram, waiting on the split and on #715) and V2-8 (depth layers, running). V2-7b (Kit seen in the study) waits for V2-8, since both touch Cambridge.

## v08 — 2026-11-30 08:11 JST — V2-8 depth in motion accepted (#721 at 3d2032f6); London paper follow-up dropped

- **#721:** round 1 (fd97bffe) used one continuous mesh, which gave about 2 px of travel and no idle life, and it left Cambridge uncaptured. fu1 cut the scenes into real layers, filled the revealed edges with the neighbouring engraving, gave the nearest layer about 20 px of travel at 1080, and added corona shimmer and drifting haze on the title. Cambridge hotspots move with their objects. Reduced motion is static. **The title and Cambridge are accepted for depth in motion.**
- **London fu2 (b4860e3):** dropped and never PR'd. The ledger rules ran through the card text, so the change made the cards worse. The paper look for the London cards stays a minor item.

Image: `art_v2/v08-title-pointer-diff.jpg` (bright = moved: the foreground moves, the sky stays).

Lesson: for parallax, ask for a measured travel per layer and judge it by a frame diff. A mesh deform can technically "move" while showing no depth.

## v09 — 2026-11-30 08:39 JST — VIS-02 passes (motion on merged main 9f2d6fd2)

Clips: `/Volumes/KIOXIA/eddington-1919-cache/director/accept/v2-motion2/9f2d6fd22b84f4cba3c128f3332fb1ddbb5dd6ca/index.md`.
- **Station, seed 77:** the full eclipse in real time. The engraved crescent, the darkening at second contact and the corona all read. Through the 0.93 cloud bank the corona is faint, as the sim says. It opens to a bright line-work corona in the 0.12 gap where the exposure is taken. The instruments read throughout.
- **Station with a clear third contact (capture-only gap, density 0.09):** the bead on the west limb and the returning crescent read clearly. Daylight returns as a paper-white engraved crescent, with the moon a hatched disc.
- **Darkroom:** the negative emerges in the tray under the developer, then the measurement desk, the ×2 zoom and the blink comparison all read.

**VIS-02 = pass.** It is set in docs/ACCEPTANCE_V2.md by the PR that carries this entry.

New backlog row **V2-10, the diamond ring as a climax beat.** In a clear third contact the ring is correct but small, a single bead with a few rays. For the moment the totality ends, it should flare: a brief bright engraved burst with long rays and a wash of light across the hatched sky over about 1–2 s, then settle into the crescent. Do not change sim timing.

Images: `art_v2/v09-05b-station-clear-third-contact.jpg`, `art_v2/v09-05b-station-clear-returning-daylight.jpg`.

## v10 — 2026-11-30 10:21 JST — VIS-01 passes (whole game on main)

Evidence:
- **Survey 2** on main ca070f27: all 39 states at 1080 and 720, plus a continuous 1080p60 walkthrough from the title to London (`/Volumes/KIOXIA/eddington-1919-cache/director/accept/v2-survey2/ca070f27cdb51cf87c8336e5184f046944530810/index.md`).
- **Survey 3** on main 839bee21: the four PRs that merged after survey 2 (#723, #726, #727, #728) (`/Volumes/KIOXIA/eddington-1919-cache/director/accept/v2-survey3/839bee21da0183e5c822a81ba6de2689314b2711/index.md`).

Verdict: the game now reads as one copperplate book from the title to London. Every scene is engraved: the station sky and console, the lightbox, the voyage chart, the darkroom tray, the measurement desk, the telegram form and London. There are no remaining app panels on a black void. Depth in motion is present on the title, Cambridge (now with Kit in the room) and Príncipe, and London drifts mildly. **VIS-01 = pass.**

Closed rows: V2-1 through V2-11 (PRs #714–#728). One minor remains open: the voyage caption cross-fade overlap, which waits for the scripts/v2 split.

Not art, passed to edd-lead: `scripts/l10n.gd:93–109` forces zh_TW under `--script` (harness only), and there are missing English entries for Start Journey (`title_screen.gd:84`) and the telegram heading (`act3_darkroom.gd:582`).

Images: `art_v2/v10-survey2-sheet.jpg` (title, Cambridge, lightbox, voyage, camp, station, tray, desk before #723, London) and `art_v2/v10-survey3-sheet.jpg` (Kit, the tray grain, the desk and telegram after #723, third contact clear and under cloud).

## v11 — 2026-12-02 20:55 JST — the v2 | v3 side-by-side, and the third-contact weather finding (#809)

Entries v11–v19 were written on 2026-12-04 from the verdict comments named in each. Captures on KIOXIA may since have moved to `pcloud:tachiko-archive/kioxia/eddington-1919/` under the same relative path. Gates of 12-01 and 12-02 that are not logged here keep their verdicts in the PR comments: #827 (Sundy returning bead), #838 (telegram send beat, accepted at 9a809648, c7345140287), #843 (London ledger and plate staging) and #858 (darkroom loupe).

- **19:04 JST, first clip: not fair** (c7341916715). The seed, the locale and the C2/C3 alignment were right, but v2 held its look-up through totality while the v3 autoplay never looked up. Neither side showed the return of light, and the sound was v3's only. I asked for the same input intent on both sides (look up for C2→C2+7 s and for C3−2 s→C3+3 s), a muted side-by-side, and a still at C3+0.5 s.
- **20:55 JST, second clip: fair** (c7344588966), in `/Volumes/KIOXIA/eddington-1919-cache/clips/seed77-v2-v3-sbs-20261202-190918/`. It went to Neon and the Owner. The forced-clear seed-2 excerpt was labelled as "what the beat looks like", never as gameplay.
- **Finding:** seeds 1–64 all had a Sun cloud density of 0.93 or more at C3. No player could see the return of light in either build. I recommended thinning the cloud over the end of totality and never forcing a clear sky. The shutter is closed by C3, so plates and scoring do not change, and Eddington's own account has the cloud thinning toward the end.
- **My D4 recommendation: v3.** In matched frames v3 puts the player in the place: the camp, the people looking up, the horizon glow under the dark Sun. v2's totality still read as a dashboard with a small sun on a brown field.

Decisions by edd-lead with Neon, under the Owner's delegation: thin the shared weather sampler (c7344604590); D4 = port the Sundy finale into the v2 station (c7347554353, c7347769248); D1 = no cold open on 12-02. The Master Plan of 12-03 brought D1 back as a 45–60 s cold open after #873. My limits for it: thin weather only, no bead and no Look Up wide shot, so that it promises nothing the game does not deliver.

Lesson: a side-by-side is fair only when both sides are driven with the same input intent across the beats being compared. Check what each side has on screen at the climax before judging which side is better.

## v12 — 2026-12-03 09:43 JST — darkroom loupe off-scale values accepted (#868 at 78267b2, merged)

Captures: `/Volumes/KIOXIA/eddington-1919-cache/director/accept/pr-868/78267b2a0ff8cf2760e03725fd9b05e9e970e484/attempt-y76kxwxq/{off-scale,in-range}-{720p,1080p}.png`. Verdict: c7363517172.

1. **Technical regression:** none. The comparator, plate list, micrometer and chart match the accepted #858 layout at both sizes.
2. **The change:** accepted. On the 4.617″ ± 3.066″ plate the eclipse dot sits at the right end of the image strip with an outward chevron. The ruler dot sits on the 2.6″ end tick, the upper whisker cap is pinned there with its own chevron, and the label row names what lies past the end ("● → 4.62″  ⊣ → 7.68″"). The value reads at once as past the scale, not as 2.6″. The in-range plate behaves as in #858.
3. **Scene readiness:** the darkroom loupe stays accepted.

Minors (backlog):
- The two stacked chevrons at the ruler end merge into a squiggle at 1080p.
- "⊣" renders as "-I" in the bundled font at 720p; a drawn cap glyph would be cleaner.
- Inherited from #858: the cream image strip's frame loses a border to pixel snapping (right and bottom at 1080p, left at 720p).

Image: `art_v2/v12-868-loupe-offscale-inset.jpg` (720p inset at 3×: off-scale above, in-range below).

## v13 — 2026-12-03 09:58 JST — thin cloud at third contact accepted (#863 at d481bf0 on v2 main, #864 at bf38f47 on v3/sundy; both merged)

Captures: `/Volumes/KIOXIA/eddington-1919-cache/director/accept/pr-863/d481bf0f074d6d51bce0d1de74e6d370899582a8/attempt-65rrawis/` and `/Volumes/KIOXIA/eddington-1919-cache/director/accept/pr-864/bf38f47a7bc7fcd782cbc72cdca0bd427c030ef5/attempt-ic07w5nl/`. Each has `{clear-late-gap,thin-c3,thin-c3-plus-0.5,thick-c3,thick-c3-plus-0.5}.png` at 1920×1080 in zh_TW. Verdicts: c7363796208 and c7363796653.

1. **Technical regression:** none on either build. The seed-77 clear look-up is unchanged.
2. **The change:** accepted on both. 49 of 64 seeds are now thin at C3, with scoring unchanged. About a quarter of seeds stay unlucky, which keeps the weather honest.
   - **v2 (#863):** on seed 2 (density 0.469) the full engraved corona shows through a light veil at C3. At C3+0.5 s the sky brightens and the west-limb streamers flare. v2 has no bead, so its return relies on the brightening.
   - **v3 (#864):** on seed 2 the #827 diamond-ring bead fires on the west limb at C3+0.5 s: a paper-white core, a warm halo and 6–8 burin spikes, the brightest point in the frame. This is the picture the D4 port must carry into v2.
   - On seed 52 (0.93) both builds still hide the Sun almost completely. Thick weather stays thick.
3. **Scene readiness:** the C3 beat now lands in shipped weather.

Minor: the #863 receipt lists the same cloud clock (302.00 s) for both thin frames. The frames differ and show the right progression, so only the label is off.

Images: `art_v2/v13-864-sundy-thin-c3-bead.jpg` (v3, seed 2, C3+0.5 s, whole frame) and `art_v2/v13-864-sun-strip.jpg` (native Sun crops: thin C3, thin +0.5 s, thick C3, thick +0.5 s).

## v14 — 2026-12-03 15:15 JST — darkroom Blink explanation: blockers cleared, acceptance held for a multi-plate still (#871 at eccfbf3a)

Stills: `/Volumes/KIOXIA/eddington-1919-cache/director/accept/pr-871/eccfbf3ac0d54d5b930fa432befbaeadbd8d2686/attempt-qhslb71l/{en,ja}-{720p-1.0x,720p-1.2x,1080p-1.2x}.png`. Verdict: c7369627784.

Both 720p × 1.2 blockers from the earlier round are fixed:
1. **The chart.** The Blink inset moved under the plate list, so the chart has its full column height. The labels sit above the grid, staggered in ja, and no longer cross the scale numbers.
2. **The plate frame.** It sits clear of the header divider above and of the "Eclipse plate" label and the Blink/Loupe row below, at both text scales. In ja the combined value stays on one line.

**Not accepted yet.** All six stills show one plate, and the chart is the one element whose layout depends on the plate count. I accept on one more still at 720p × 1.2, in ja and in en, with:
- the most plates a run can measure (6);
- included and excluded plates mixed;
- one plate whose whisker passes 2.6″, such as the #868 120 s plate.

I check that the row labels do not collide, that the rows stay clear of the Combined row, and that the off-scale row pins at the end the way #868 does. The PR head has since moved to 965ec941, which adds the full-chart test; the acceptance must name the head that was captured.

Minors (backlog):
- ja: the inset caption 「乾板3・オックスフォードは輪、日食は点」 leaves 「点」 alone on its line.
- en at 720p × 1.0: "How far the stars moved on each plate" leaves "plate" alone on its line.

Image: `art_v2/v14-871-ja-720p-1.2x.jpg` (the single-plate state at the worst case).

## v15 — 2026-12-03 19:03 JST — London desk plate becomes a glass negative (#879 at 2db28c40, merged)

1. **2026-12-02 22:53 JST: the Newton-portrait hall candidate was rejected as a drop-in** (#810 c7347649473). The dialogue box buried the table, it was a different room, the wall was a halftone screen and not burin hatching, and it had no provenance. The idea went on to become the Burlington House beat (v16). It also exposed an inherited defect: the eclipse plate on Ashby's desk was a positive print, white corona on black.
2. **2026-12-03 16:57 JST: negative v1 accepted with one retouch** (#810 c7371630206). The edit was registered: the difference against the stage plate was 2.1% of pixels, all inside the plate. The plate read as a negative at last, but the field was the same warm cream as the newspaper, so it read as card. I asked for a grade only: cooler neutral grey, 10–15% darker, nothing outside the mask.
3. **19:03 JST: v3 accepted** (#879 c7374670133). The clean field (174, 171, 161) sits on the darkroom plate hue, and the lavender cast of v2 is gone. At play scale it reads as grey glass on wood. Outside the plate the file differs from main by JPEG re-encode noise only.

Scene readiness: the London desk is otherwise unchanged. Minors: the four-point star sparkles are a little decorative for a plate, and the small lump on the upper-right limb reads as a prominence.

Rule from this entry: **every plate the player sees after the darkroom is a negative** (pale field and disc, dark corona, dark star dots). It is the object the player measured, and they must recognise it in one glance.

Image: `art_v2/v15-879-london-negative-before-after.jpg` (2×: v2 left, v3 right).

## v16 — 2026-12-03 20:07 JST — Burlington House empty hall plate v2 accepted for #880

Plates: `/Volumes/KIOXIA/eddington-1919-cache/workbench-art-20261202/burlington-hall-v2/burlington_hall_empty_v2.jpg` (1376×768, SHA-256 d8ddc243…01ac9), with v1 in `burlington-hall-v1/`.

- **17:28 JST, v1: accepted with one retouch** (#810 c7372324698). The hall is empty and seen from the back; the only face is the Newton portrait after Kneller. The eye runs aisle → lectern → Newton → eclipse screen, which is the reading order of the beat. The walls are tapered burin hatching, and the window light is built from line density. Retouch, inside the lantern screen only: replace the ringed crescent on the limb with a flame-shaped prominence, and show the plate as a negative.
- **20:07 JST, v2: accepted** (#880 c7376243215). v1 and v2 differ in one 200×177 region, the screen, and by 0 everywhere else. The screen now shows a pale field and disc, dark tapered streamers and dark star dots under warm lantern light. The prominence fits: the 29 May 1919 eclipse is known for its large one.

Still to judge on #880: the beat in motion as a 1080p60 clip, with its silence, its caption and the fade to the desk.

Minors: the dark wedge streamer left of the disc is heavier than the others; a thin dark band runs along the bottom inside the screen frame; the scrolled pew ends lean toward a chapel.

No image here: the plate enters the repository with #880, which carries its provenance and rights rows.

## v17 — 2026-12-03 20:55 JST — Phase B stage plates (issue #37; plates by Neon)

Folder: `/Volumes/KIOXIA/eddington-1919-cache/workbench-art-20261202/`. All are 1376×768, q94, 4:4:4.

- **Enclosed box v1: accepted** (`phase-b-plates-1to4/cambridge_enclosed_box_v1.jpg`, c7376796156). The physics reads without words and in the right order: the ball falls in the box on the ground, falls the same way in the box accelerating in space, and the light crossing the accelerating box bends down by Δy against a dashed straight line. The hand is the notebook's. Minor: the hatching around the middle box ends in a soft smudge.
- **Sobral camp, clear and July night: v1 accepted with one retouch at 20:30 JST; v2 accepted at 20:55 JST** (`sobral-v2/`, c7377361982).
  - v1 had the right instrument logic: two horizontal tubes, each fed by its own coelostat. But the astrographic tube was about twice too fat and read as a cannon, the 4-inch was not the longer instrument (about 19 ft of focal length against about 11 ft), and the night lantern light was an ochre wash.
  - v2 corrects the proportions with the same mask on both plates, so day and night still register at 2×. The night light is now opened-up hatching on the tent wall and the ground.
  - Minor: the night plate lost its lantern, so the lit tent wall has no visible source.
  - The scene itself is judged in the B2 PR's captures, with the dialogue box and the chapter's real light.
- **Mercury rosette v1: rejected for its geometry; the desk and paper are kept** (c7376796156). The ellipses do not precess about the Sun: the perihelion points sit at about 100, 116 and 137 px from S. A teaching plate that draws the mechanism wrong is worse than none. The redraw comes from math: one orbit with e ≈ 0.4–0.5 and S at a focus, drawn 4–6 times, each turned by a fixed Δϖ of about 12–15° about S, inked as tapered burin lines and composited onto this plate's paper.

Each accepted plate enters the repository in its integration PR with a provenance file and its ASSET_RIGHTS_V2 and STEAM_CONTENT_SURVEY rows.

Lessons:
- Instrument plates need proportions checked against a figure in the same plate. Príncipe and Sobral both used coelostats feeding fixed horizontal tubes, so a tilted refractor on a tripod is wrong for either site. The v1 store capsules (#817) have that defect.
- A diagram that teaches a mechanism is drawn from the math and then inked. It is not generated as an image.

## v18 — 2026-12-03 21:36 JST — art rules for Phase A.5 (lit 2.5D Cambridge and the darkroom bench)

The Owner's verdict at 21:18 JST: the v2 screens read as a web game. Phase A.5 therefore comes before Phase B, with two lanes, each opening with one benchmark vignette: V1, a lit 2.5D Cambridge study (#887), and V2, a physical darkroom bench (#888) and telegraph desk. At 21:33 JST the Owner dropped the web target; the game is native Forward+ only. The rules below are my two posts on lead-board `edd-polish-oversight-20261201` (21:18 and 21:36 JST), merged. They replace my earlier atmosphere rule where the two conflict.

The diagnosis is right: column panels, black tooltip tags and floating forms over blur are the web-game tells. The cure is diegetic objects in the engraving hand.

- **One hand, lit.** Light changes the engraving; it never paints over it. Normal maps come only from paper grain, plate emboss and wood grain, at low amplitude. Lamps are warm, low-contrast pools. Specular highlights sit only on brass and glass. A lit frame that reads as a 3D render or as plastic fails.
- **Depth from line first.** Layers separate by line density and tone (aerial perspective) plus parallax. A dolly-in with a vignette is fine. The lightbox glow is paper-white plus opened hatching, not bloom.
- **Forward+ effects are allowed in the benchmark vignettes, and the frames decide.** That covers depth of field, volumetric shafts, PBR brass and a red-lit bench. My expectations, so the work plans for them: depth of field works better as a transition (a focus pull into the eyepiece or the lightbox) than as a resting state; light shafts read best as hatched or opened-line shafts; PBR brass needs a line or hatch pass on top. A soft fog gradient, a bokeh blob or chrome-like brass fails. The same feature drawn into the line work passes.
- **Motion as engraved marks.** Rain is short engraved diagonal strokes on the glass with subtle refraction. Dust is a few tiny ink or paper specks inside a light shaft, never soft glowing blobs. Lamp flicker is a small change in the light pool, not a strobe. The telegraph spark is a 1–2 frame point with no bloom halo. Every effect has a reduced-motion state that is a clean still.
- **V1 Cambridge.** The hover cue is a thin engraved brass contour around the object plus a small diegetic pointer. Labels appear only on focus, in the house serif on a paper slip, never in a black box.
- **V2 darkroom.** Keep the plate negatives' neutral grey (v14, v15). Plates were measured by a lamp or a north window on a measuring bench, not under a safelight, so red light belongs to a developing beat if there is one. If a benchmark shows a red bench clashing with the grey negatives, the bench goes warm. Point marks and error bars ink onto the notebook as pen strokes. The comparator eyepiece is a circular crop with an engraved brass rim.
- **V2 telegraph.** The draft is real paper in a pencil hand. The key has travel. The tape feeds from the reel, head first; that corrects the tail-first feed accepted as a minor on #838.

**The pass test:** next to `principe_camp.jpg` and the current London desk, the frame must still read as one copperplate hand.

**Gate for each lane:** one small benchmark vignette first, shown as a 1080p60 clip of at least 10 s, a reduced-motion still, and native stills of the worst case (720p × 1.2, ja). Then scale up.

## v19 — 2026-12-04 00:16 JST — open gates and backlog minors

VIS-01 and VIS-02 still pass on main. No new backlog row is opened; the items below are minors or gates in progress.

Waiting for captures (the GPU window is open until 2026-12-04 09:00 JST):
- #887 V1 Cambridge benchmark and #888 V2 darkroom bench benchmark, judged against v18.
- #871: the multi-plate still (v14).
- #880: the Burlington beat as a clip (v16).
- #873: D4 port P3, the Sundy finale in the v2 station. The frame to match is `art_v2/v13-864-sundy-thin-c3-bead.jpg`.
- Later: the Mercury rosette redraw (v17), #878 voyage diagram, #877 Settings widgets, #884 notes cards, #885.

Open minors, none blocking:

| Where | Minor |
|---|---|
| Darkroom loupe (#868) | Stacked chevrons merge at 1080p; "⊣" renders as "-I" at 720p; the image strip frame loses a border to pixel snapping. |
| Darkroom chart (#871) | ja 「点」 and en "plate" left alone on a line. |
| Station receipt (#863) | Same cloud clock printed for both thin frames. |
| Telegram (#838) | The tape feeds tail first; the V2 telegraph desk replaces it. |
| London desk (#879) | Decorative four-point star sparkles on the plate. |
| Burlington hall (#880) | Heavy wedge streamer; dark band at the screen's bottom edge; chapel-like pew ends. |
| Sobral night (v17) | No lantern as the source of the lit tent wall. |
| Enclosed box (v17) | Soft smudge where the hatching around the middle box ends. |
| Store capsules (#817) | v1 shows a tilted refractor; Príncipe used a coelostat feeding a fixed horizontal tube. Parked with the store. |
| Voyage | Caption cross-fade overlap (carried from v10). |
| Text widows | ja 「ない」 and zh_TW 「著。」 left alone on a line (from my handoff notes; the source frames were not recorded). |

## v20 — 2026-12-04 01:05 JST — v2 is frozen; the log continues in ART_V3.md

The Owner watched the live v2 captures (#871, #884), judged that they still read as web forms, and approved a full-3D restart (lead-decision on #1, c7384268680). All v2 UI work and its queued GPU captures stop.

- The gates listed as waiting in v19 (#871, #873, #880, #887, #888, and the later ones) end without a verdict. Their PRs stay open as drafts for reference.
- VIS-01 and VIS-02 describe the v2 game and stay as recorded; they do not carry over to v3.
- What carries over: the story plates and their verdicts as raw material (v15–v17), the negative rule (v15), the instrument history (v17), and the principles at the top of this log.
- v18 is replaced, for the 3D bench slice, by the art bar in docs/design/ART_V3.md v01.
