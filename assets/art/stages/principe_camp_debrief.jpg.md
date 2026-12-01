# Príncipe camp, sunlit debrief

Made for Eddington 1919 #810 with `openai-image edit`, model `gpt-image-2.6-sunburst`, high quality. The base image is `assets/art/stages/principe_camp.jpg`. The likenesses follow the project's Eddington and Cottingham engravings. `assets/art/plates/sundy_arrival.jpg` supplied the engraving reference.

## Edit 1

2026-12-02 06:08:33 JST. US$0.07941. 1536×1024 opaque PNG. Inputs in submission order.

- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-edit-base.png`
- `assets/art/portraits/eddington_engraving.jpg`
- `assets/art/portraits/cottingham_engraving.jpg`
- `assets/art/plates/sundy_arrival.jpg`
- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-debrief-mask.png`

Verbatim prompt

```text
Precision masked edit of image 1, the existing 1376-by-768 historical copperplate Príncipe eclipse camp in a padded 1536-by-1024 canvas. Keep its four plain margins exactly as supplied: 80 px left and right, 128 px top and bottom. The image rectangle remains exactly in place at x=80 to 1455 and y=128 to 895. Preserve the exact native viewpoint, perspective, silhouettes, and edge positions of the original shelter roof and posts, hills and horizon, palms, house, stone pier, mirror, drive box, telescope and its two trestles. The mask permits weather and figures; keep the fixed objects identical even where an editable area crosses them, except where a person naturally occludes one. No redraw or movement of those objects. Use images 2 and 3 as period likeness references for Arthur Eddington and Edwin Cottingham respectively, image 4 as the engraving hand reference. Match the original print: black-brown ink on warm ivory paper, fine tapered burin strokes and parallel and crossed hatching. Every change in tone is from line density and open paper. No gray washes, airbrush, grain, stipple, border, signature, labels, or extra people. Treat the original alignment as a hard constraint. Figure coordinates below refer to the original inset and are measured from its top-left corner.

Post-eclipse Príncipe, the rain just passed and direct sun has returned. In the sky show bright openings in receding finely engraved cloud banks, with direct sunlight from upper left. Puddles reflect the bright sky and slender shelter posts. Draw cast shadows on the wet ground all angled toward screen right with the same slightly down-screen slope, as illuminated by the one sun. The cut lines leave cream paper open and bright in the sun breaks and puddle glints. Eddington is the clean-shaven, lean dark-haired man from reference 2, in the same dark three-piece suit, upright under the shelter in front of the tube. Show his full body about 190 px tall. Put his head near inset (989, 349), torso near (990, 402), and boots around (1001, 535). He stands at ease with one hand near his waist and the other at his side, suit dark against the paler gap, looking across the camp in a relaxed three-quarter stance. At inset (1101, 555) put a closed low wooden plate-holder equipment box on the ground, with simple brass hardware and no label. It carries no suggestion of a result or visible plate. Eddington alone.
```

## Edit 2

2026-12-02 06:11:40 JST. US$0.091133. 1536×1024 opaque PNG. Inputs in submission order.

- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-debrief-scale-guide.png`
- `assets/art/portraits/eddington_engraving.jpg`
- `assets/art/portraits/cottingham_engraving.jpg`
- `assets/art/plates/sundy_arrival.jpg`
- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-debrief-try-1.png`

Verbatim prompt

```text
Use the first image as the exact composition. It is the original 1376×768 Príncipe camp plate padded inside a 1536×1024 canvas, with a pasted-in guide for the positions and small size of the people. Keep its four margins exactly: 80 px left/right, 128 px top/bottom. Do not stretch, crop, zoom, redraw, or move the hills, horizon, shelter roof and posts, stone pier, mirror, drive box, telescope, camera or trestles, palms or house. Cleanly finish the guided people in place. Preserve the size of the dark silhouettes already supplied in image 1: each person is only around 206 pixels tall including hair and shoes, around 27% of the inner image's height. Preserve the locations of their heads and shoes. The Eddington torso center must be near padded position x1071 y527. Use image 2 for Eddington's face, image 3 for Cottingham's face, and image 4 for the project's use of burin hatching. Use image 5 ONLY as a sketch for weather, ground, and lighting, ignoring its large figures. 
Eddington only, standing at ease. His head starts at about y458 on the padded canvas, torso at y535, shoes at y667. This foot position is in the receding ground. Follow the existing figure in the scale guide. Add the low closed wooden plate-holder box from image 5, on the same patch of ground.
Cloud breaks and bright sky reflecting in shallow puddles. The sun is from upper left and every cast shadow falls consistently toward screen right, sloping very slightly downward. Reflections of posts should remain vertical and broken by ripple cuts as in the weather sketch.
Black-brown ink on warm cream paper, with fine tapered parallel and crossed hatch lines. Draw elevations and tones with ink strokes and bare paper only. No wash, airbrush, grain, stipple, text, borders, or extra people.
```

## Edit 3

2026-12-02 06:15:53 JST. US$0.090938. 1536×1024 opaque PNG. Inputs in submission order.

- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-debrief-local-guide.png`
- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-edit-base.png`
- `assets/art/portraits/eddington_engraving.jpg`
- `assets/art/portraits/cottingham_engraving.jpg`
- `assets/art/plates/sundy_arrival.jpg`
- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-debrief-local-mask.png`

Verbatim prompt

```text
Make a surgical finishing edit to image 1, a registered illustration of the 1919 eclipse camp. Its drawing area is x80–1455, y128–895 in the 1536×1024 padded canvas. Image 1 already has the exact final figure scale, pose and location; the job is to integrate the cutout and restore the local background around it inside the editable mask, following the fixed landscape in image 2. Never move objects and never enlarge a person. Do not rescale or recenter the frame. Keep the original roof, posts, hills, horizon, stone pier and drive, mirror, tube, trestles, house and palms locked in place. Use image 3 for Eddington's likeness, image 4 for Cottingham's likeness, and image 5 for the engraving hand. Keep all pixels outside the mask unchanged.
The only figure is Eddington. He is already pasted into the right half of the scene in his smaller position just left of the right trestle. Preserve the existing small silhouette exactly with feet on the wet earth, from y531 to y737 inclusive in the padded canvas, and x1000 to x1070. Do not make him larger or move his head or boots. Restore the telescope and trestle where the old standing figure was patched out. Redraw the wet ground through the short patched area beside his feet and give him a cast shadow toward screen right and slightly down, parallel to the post shadows. Leave the plate-holder case as is.
Keep the same light, weather, line density, black-brown ink, and warm cream paper as the neighboring area of image 1. Tone entirely from tapered burin hatch lines, no washes, blur, stipple, grain, airbrushing, text, border, or new figures.
```

## Post-processing

2026-12-02 06:20:19 JST. Pillow cropped the 1536×1024 output at (80, 128, 1456, 896). The crop registered directly to the original. Thirty-two named landmark templates on the saved JPEG matched within 2.24 px. The third edit supplied the weather, fixed features and plate-holder box. Its Eddington was traced, resized to 211 px tall, and placed beside the right trestle. The second edit, original camp, and neighboring puddle linework supplied the revealed background. The new ground shadow uses hatched strokes and follows the shelter shadows. The artwork retains its ink and cream-paper palette. Pillow saved at 1376×768, JPEG quality 94, 4:4:4.

The raw edits, guides, and registration evidence are in `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST`.

## edd-art revision

2026-12-02 06:29:07 JST. One built-in ImageGen edit. The sole input was the PR’s debrief JPEG.

```text
Make a surgical lighting and restoration edit to the existing historical Príncipe eclipse camp copperplate. Use the supplied image as the exact wide frame and fixed geometry. Clean the pale, translucent vertical ghost patch immediately left of Eddington's legs (original 1376x768 pixels x930–950, y490–565, about 68% across and 64–74% down). Replace the patch with coherent ground marks behind his legs and leave his outline unchanged. On the wet ground draw distinct, short cast shadows from one high sun at upper left. Every shadow goes toward screen right, sloping very slightly down, about one unit down for four right. Attach them to the bases of the shelter posts, the feet of both telescope trestles, the stone pier, the stacked small wooden crates left of the pier, the closed rectangular equipment case at the lower right, and both of Eddington's boots. Each shadow must be drawn from fine tapered parallel and crosshatched engraved ink cuts on the existing cream paper, visible and intentional. Shadows are angular and short, preserve broken white puddle glints. Change only the mentioned patch and the little areas of ground occupied by the new shadows. The telescope, its supports, figure, mirror, roof, landscape, composition and their original positions must be preserved. No visible changes elsewhere, no wash, no smooth gray shapes, no frame or text.
```

Only the modeled ground immediately left of Eddington was composited to remove the ghost. The shadows were hand-hatched with a common down-right slope of 0.22, from a high sun at upper left. Contact hatching starts at the posts, both trestles, pier, crates, closed plate-holder box and boots. The mask reduces the new ink over the lightest puddle glints. The final JPEG is 1376×768, quality 95, 4:4:4. All 32 landmark offsets relative to the original remain within 2.24 px using the accepted plate as a registration reference. The built-in tool did not provide an API cost receipt for this edit.

The raw edit and revised check sheet are in `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/edd-art-revision`.
