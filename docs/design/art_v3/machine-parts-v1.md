# The measuring machine, part by part (v1, limits made two-sided on 2026-12-04 after ART_V3.md v06)

edd-art, 2026-12-04 06:58 JST. For the machine-model lane of the 3D bench slice (ART_V3.md v02 item 6). It goes with the art bar (ART_V3.md v01) and the two target frames in `/Volumes/KIOXIA/eddington-1919-cache/v3-art/bench-target/`.

## What this is for

The machine is the hero of the slice. In the first frames it read as boxes with a cloud pattern, with no brass to be seen. A person looking at frame A should recognise at once a precision instrument of about 1910: a black iron casting carrying brass slides, a steel screw, silvered scales and a brass microscope.

The spec says what each part is made of, how it was made, and how big it is. How it was made is the important column, because it decides the form:
- **Cast** (iron or brass poured in a mould): soft forms. Sides lean in by 3–5°. Faces meet in fillets of 3–6 mm. Outer edges are rounded 1.5–2 mm. No face is perfectly flat-and-square to its neighbour.
- **Turned** (cut on a lathe): bodies of revolution with crisp steps, each step with a 0.3–0.5 mm chamfer. Round at any camera distance: 64 or more segments at drum size, 32 or more on small parts.
- **Machined** (planed or milled bar and plate): flat and square, with a 0.5 mm chamfer on every edge.
- **Sheet** (cut and bent plate, 1–1.5 mm thick): thin, with visible thickness at the edge.

The mechanism stays as it is: positions, axes, what turns and what slides, the pick areas, and the node names. This spec changes form and finish only. Where a form here cannot hold the mechanism, the mechanism wins, and say so in the report.

## The unit

**D = the diameter of the drum's knurled grip, 68 mm now.** Proportions below are in D so they survive a rescale.

## The four finishes

| Finish | Colour (sRGB) and gloss | Variation | Where it wears |
|---|---|---|---|
| **Japanned iron** | Near-black, about (28, 28, 27). Semi-gloss, roughness 0.30–0.45. | A fine orange-peel, grain under 1 mm. On a flat face the tone varies by ±1 to ±4 levels, and the semi-gloss shows as a soft highlight peaking at 90–140 where the surface faces the lamp. **No cloud or blotch pattern at any scale**; the first frames had blotches of ±30. | Chips only within 2 mm of outer edges and on raised corners, showing grey iron (115, 115, 108). At most one edge in three is chipped. |
| **Lacquered brass** | About (190, 150, 85), metallic, roughness 0.30–0.55. Never chrome, never yellow gold. | Fine straight scratches along the direction of use. Large-scale tone varies by no more than ±8 levels. | Brighter and smoother where hands go: knurl crests, the lever knob, the eyepiece collar. Darker, to about (120, 90, 47), in recesses and around screw heads. |
| **Silvered scale** | Matte pale silver, about (208, 206, 196), roughness 0.50–0.65. It is a metal surface with a fine even grain. It must not read as chalk or paper. The cues that carry it, in frame B: a highlight stripe along the drum's axis on the lamp's side, peaking at 225–245 over 15–25% of the visible height, with the band falling to 110–140 on the far side; the grain visible inside the highlight only; a chamfer at both ends of every band, showing as a bright line 1–2 px wide; a dark seam 1–2 px wide between parts; a warm tint from the brass grip on the nearest tenth of the scale band. | Even. A slight warm tarnish toward the edges of each ring. | Engraved lines and numerals are filled black, about (25, 24, 22), and sit very slightly below the surface. |
| **Bright steel** | Neutral grey, about (150, 152, 155), metallic, roughness 0.25–0.40. | Fine turning marks around the axis. | Screw heads may be blued: dark blue-black, about (30, 34, 48). |

Glass (lenses, the opal sheet, the plate) keeps its present materials.

## Parts

Regions are approximate boxes in the 1536×1024 target frames: A = `bench-target-A-v1.png`, B = `bench-target-B-v1.png`. Read `bench-target/README.md` for what not to copy from them.

### 1. Bed (nodes Plinth, Web, Deck, Foot)
- **Made:** one iron casting.
- **Finish:** japanned iron.
- **Size:** footprint 4.7 D × 3.6 D, 0.75 D tall. Keep the present size.
- **Form:** one piece, not three stacked slabs. The plinth steps in to the deck through a concave fillet. The top face is the only machined face: its rim is a bright 2 mm band of bare iron where the japanning was planed off. Four round feet, 0.35 D across, sit under the corners, each with a countersunk slotted screw.
- **Target:** A, x 265–1085, y 560–960.

### 2. Way (node Way)
- **Made:** machined brass bar. **Finish:** lacquered brass, with a brighter lapped stripe where the slide runs.
- **Form:** flat and square, chamfered, held by two slotted steel screws.
- **Target:** B, x 60–330, y 190–440, and x 1170–1536, y 580–720.

### 3. Microscope arm (nodes Pedestal, Column, Head)
- **Made:** one iron casting. **Finish:** japanned iron.
- **Size:** 0.9 D wide at the foot, tapering to 0.45 D at the head; the head sits about 2.5 D above the deck, as now.
- **Form:** this is the largest change. It is a swan-neck arm: it rises from a broad foot bolted to the deck, curves forward over the stage in one sweep, and ends in a split ring that clamps the microscope tube with one brass thumbscrew. Its section is a rounded I or oval, never a square post. It is not three boxes.
- **Target:** A, x 320–560, y 150–600.

### 4. Objective (node Objective)
- **Made:** turned. **Finish:** lacquered brass; the nose ring is bright steel or blackened.
- **Size:** body 0.45 D across, nose 0.30 D; its lower end hangs 8–12 mm above the plate.
- **Form:** a stepped vertical tube with a knurled collar. Its underside catches the cool light from the light box.
- **Target:** B, x 860–1130, y 0–170.

### 5. Eyepiece (nodes Tube, FieldStop, Lens)
- **Made:** turned. **Finish:** lacquered brass draw-tube; the eye cup and field stop are blackened brass, about (20, 20, 20), matte.
- **Size:** 0.5–0.6 D across, about 1.2 D long, inclined toward the viewer as now.
- **Form:** three stepped sections, a knurled collar below the eye cup, and a shallow black eye cup around the lens. Where the inclined tube meets the vertical objective there is a small cast brass elbow housing with two slotted screws. On the side of the tube sits a pair of knurled brass focusing wheels, 0.35 D across, on one spindle.
- **This is the ring the player looks into.** In the eyepiece view (ART_V3.md v03 item 1) the field sits inside this collar and eye cup, so its top face must hold up at the closest camera in the slice: a round, lit brass rim with a knurled outer edge and a black inner cone.
- **Target:** A, x 565–710, y 25–395 (the target's tube is vertical; ours stays inclined).

### 6. Carriage (nodes Slide, ScrewNut, CrossSlide)
- **Made:** machined brass castings. **Finish:** lacquered brass.
- **Form:** square, chamfered blocks and plates. The cross slide carries an engraved, black-filled millimetre scale along its front edge, like a rule. Slotted steel screws at the joints.
- **Target:** A, x 580–820, y 570–760.

### 7. Plate frame (nodes PlateWay, CatchingEdge) and light box
- **PlateWay, made:** cast iron frame around the plate opening. **Finish:** japanned iron, chipped on its inner top edge where plates go in and out.
- **CatchingEdge, made:** four sheet-brass spring clips, each about 0.25 D long with one slotted screw, holding the plate at its corners. They replace the long brass edges.
- **Light box:** an opal glass sheet, 3 mm thick, in the opening under the plate. It is milky white, lit from inside, and shows a 3–5 mm margin around the plate.
- **Target:** A, x 410–850, y 340–600; clips at B, x 590–670, y 250–310 and x 1320–1400, y 380–460.

### 8. Micrometer screw and bearing (nodes Screw, ScrewThread, Bearing, BearingFoot)
- **Screw, made:** turned. **Finish:** bright steel, not brass. A micrometer screw of this kind is steel.
- **Size:** 0.25–0.35 D across, with a fine thread of about 1 mm pitch.
- **Bearing, made:** a cast iron pillow block (japanned) with a turned brass bush, capped by two slotted screws.

### 9. Drum (nodes TurnCounter, Vernier, ScaleBand, DiamondGrip, EndCap)
This is the part the player reads, and frame B is its portrait.
- **One drum on one axis.** The rings sit shoulder to shoulder, with a gap of at most 0.5 mm between them, so they read as one turned body with bands. They must not read as separate discs.
- **TurnCounter and ScaleBand, made:** turned rings. **Finish:** silvered scale. Diameter 0.94 D.
  - Division lines: the long ones 3–4 px wide in frame B, the short ones 2–3 px, square-ended.
  - Numerals: engraved instrument numerals, upright and light in weight, 24–30 px tall in frame B with strokes of 2–2.5 px. The numerals of the ledger's face would do. They run around the drum so that they read upright from the viewer's seat.
- **Index (node Vernier), made:** a fixed sheet index plate, 1.5 mm thick, **silvered**, bridging the scale band from the bearing side and held by two slotted screws. It carries the vernier divisions on a bevelled edge that almost touches the drum, and one clear index line, 3–4 px wide in frame B. If the vernier must stay a ring for the mechanism, keep the ring and add this plate as the fixed line the eye reads against.
- **DiamondGrip, made:** turned and knurled. **Finish:** lacquered brass, with the crests polished brighter and the grooves darker. Diamond knurl of 1.0–1.2 mm pitch. The knurl stays sharp, with no shimmer, when the drum turns in frame B.
- **EndCap, made:** turned. **Finish:** lacquered brass. A shallow dome with fine concentric turning rings and one central slotted screw.
- **Size:** grip D across; the whole drum about 1.3 D long.
- **Target:** B, x 0–820, y 430–1024 (knurl and scale ring), and x 440–740, y 400–600 (the index plate); A, x 915–1065, y 650–800.

### 10. Blink lever (nodes DetentBlock, Pivot, Arm, ThumbRest)
- **DetentBlock, made:** cast iron bracket. **Finish:** japanned iron.
- **Pivot, made:** turned brass boss with a central slotted screw.
- **Arm, made:** machined brass flat bar, tapering from 13 mm at the pivot to 9 mm at the knob, about 1.1 D long.
- **Knob (ThumbRest), made:** a turned brass ball, 0.3 D across, truly round (32 or more segments), worn bright. It is the most-touched thing on the machine. In the first frames it was a pale eight-sided ball.
- **Target:** A, x 230–400, y 470–700.

### 11. Screws
- **Made:** turned. **Finish:** bright or blued steel.
- Slotted heads at every joint where a real machine has one: the feet, the way, the arm's foot, the bearing cap, the index plate, the clips, the pivot, the end cap. At least twelve are visible in frame A. Their slots point in different directions.

### 12. Inventory plate
- **Made:** a small oval sheet-brass plate, about 0.6 D wide, on the front face of the bed, held by two pins.
- Engraved and black-filled in copperplate script: "Cambridge Observatory" and "No. 4". No maker's name.

## What I judge it on

The same frames as the slice gate, at native 1920×1080 from the running game:
- **Frame A:** the machine reads as iron, brass, steel and silver from the seat. The arm reads as a casting and the microscope as turned brass. No cloud pattern anywhere.
- **Frame B:** the drum is one brass-and-silver body. A reading can be taken against the index line. The knurl is sharp.
- **The eyepiece frame before the focus pull** (from the eyepiece lane): the eyepiece collar and eye cup read as the ring the eye is about to meet.

Fails: any part still a plain box; brass that reads as mustard paint or as gold; silver that reads as chalk; blotches on the iron; a faceted round part; razor edges.
