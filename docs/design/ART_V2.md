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
