# Príncipe camp, storm arrival

Made for Eddington 1919 #810 with `openai-image edit`, model `gpt-image-2.6-sunburst`, high quality. The base image is `assets/art/stages/principe_camp.jpg`. The likenesses follow the project's Eddington and Cottingham engravings. `assets/art/plates/sundy_arrival.jpg` supplied the engraving reference.

## Edit 1

2026-12-02 06:07:48 JST. US$0.079645. 1536×1024 opaque PNG. Inputs in submission order.

- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-edit-base.png`
- `assets/art/portraits/eddington_engraving.jpg`
- `assets/art/portraits/cottingham_engraving.jpg`
- `assets/art/plates/sundy_arrival.jpg`
- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-arrival-mask.png`

Verbatim prompt

```text
Precision masked edit of image 1, the existing 1376-by-768 historical copperplate Príncipe eclipse camp in a padded 1536-by-1024 canvas. Keep its four plain margins exactly as supplied: 80 px left and right, 128 px top and bottom. The image rectangle remains exactly in place at x=80 to 1455 and y=128 to 895. Preserve the exact native viewpoint, perspective, silhouettes, and edge positions of the original shelter roof and posts, hills and horizon, palms, house, stone pier, mirror, drive box, telescope and its two trestles. The mask permits weather and figures; keep the fixed objects identical even where an editable area crosses them, except where a person naturally occludes one. No redraw or movement of those objects. Use images 2 and 3 as period likeness references for Arthur Eddington and Edwin Cottingham respectively, image 4 as the engraving hand reference. Match the original print: black-brown ink on warm ivory paper, fine tapered burin strokes and parallel and crossed hatching. Every change in tone is from line density and open paper. No gray washes, airbrush, grain, stipple, border, signature, labels, or extra people. Treat the original alignment as a hard constraint. Figure coordinates below refer to the original inset and are measured from its top-left corner.

1919 expedition arrival in an active tropical rainstorm. Inside the sky mask build a low, strongly dark, weighty bank of interlaced densely engraved storm clouds across the clearing, dark all the way down toward the fixed hills, with subtle thin rain cuts. Let the existing hills and palms show in front of it. Rain-dark earth with engraved puddles and soft broken reflections. Draw two natural, dignified adults, approximately 175–188 px tall, so they look like people at their stations. Eddington is the dark-haired, lean man from reference 2, in his dark three-piece suit, in front of the right half of the tube beneath the shelter. Put the center of his torso precisely at inset (991, 399), head around (991, 350) and boots around (1001, 526). Turn him to the right in a three-quarter working pose, reaching toward the left edge of the existing rectangular camera plate box toward (1088, 415). Render a clean dark suit silhouette against the paler gap. Cottingham is the older man from reference 3, in a waistcoat and rolled sleeves, with his body just left of the existing clockwork drive box. Place his head near inset (507, 394) and boots near (505, 568), with his hand at the box near (550, 473). Keep the front-left shelter post and the stone pier visible. Only Eddington and Cottingham.
```

## Edit 2

2026-12-02 06:11:00 JST. US$0.091228. 1536×1024 opaque PNG. Inputs in submission order.

- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-arrival-scale-guide.png`
- `assets/art/portraits/eddington_engraving.jpg`
- `assets/art/portraits/cottingham_engraving.jpg`
- `assets/art/plates/sundy_arrival.jpg`
- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-arrival-try-1.png`

Verbatim prompt

```text
Use the first image as the exact composition. It is the original 1376×768 Príncipe camp plate padded inside a 1536×1024 canvas, with a pasted-in guide for the positions and small size of the people. Keep its four margins exactly: 80 px left/right, 128 px top/bottom. Do not stretch, crop, zoom, redraw, or move the hills, horizon, shelter roof and posts, stone pier, mirror, drive box, telescope, camera or trestles, palms or house. Cleanly finish the guided people in place. Preserve the size of the dark silhouettes already supplied in image 1: each person is only around 206 pixels tall including hair and shoes, around 27% of the inner image's height. Preserve the locations of their heads and shoes. The Eddington torso center must be near padded position x1071 y527. Use image 2 for Eddington's face, image 3 for Cottingham's face, and image 4 for the project's use of burin hatching. Use image 5 ONLY as a sketch for weather, ground, and lighting, ignoring its large figures. 
Two men only: Eddington in the dark suit with arms toward the plate box; Cottingham beside the clockwork box in his waistcoat and rolled sleeves. Eddington starts at about y454 on the padded canvas, torso at y530, shoes at y660. Cottingham starts about y496 and his shoes are near y702. These foot positions are in receding ground behind the foreground puddles. Work at the scale guide positions.
A rain-dark cloud bank, rain, and wet ground with puddles. Use engraved rain slashes and cloud hatch lines over the lighting of the first weather sketch, but keep the sky and ground brightness separated and Eddington’s silhouette readable.
Black-brown ink on warm cream paper, with fine tapered parallel and crossed hatch lines. Draw elevations and tones with ink strokes and bare paper only. No wash, airbrush, grain, stipple, text, borders, or extra people.
```

## Edit 3

2026-12-02 06:15:12 JST. US$0.090793. 1536×1024 opaque PNG. Inputs in submission order.

- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-arrival-local-guide.png`
- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-edit-base.png`
- `assets/art/portraits/eddington_engraving.jpg`
- `assets/art/portraits/cottingham_engraving.jpg`
- `assets/art/plates/sundy_arrival.jpg`
- `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/camp-arrival-local-mask.png`

Verbatim prompt

```text
Make a surgical finishing edit to image 1, a registered illustration of the 1919 eclipse camp. Its drawing area is x80–1455, y128–895 in the 1536×1024 padded canvas. Image 1 already has the exact final figure scale, pose and location; the job is to integrate the cutout and restore the local background around it inside the editable mask, following the fixed landscape in image 2. Never move objects and never enlarge a person. Do not rescale or recenter the frame. Keep the original roof, posts, hills, horizon, stone pier and drive, mirror, tube, trestles, house and palms locked in place. Use image 3 for Eddington's likeness, image 4 for Cottingham's likeness, and image 5 for the engraving hand. Keep all pixels outside the mask unchanged.
The only figure being retouched is Cottingham on the LEFT, the older man in rolled shirt sleeves and waistcoat beside the clockwork drive. His smaller pasted silhouette is the final location and scale. His head begins at x592 y510 on the padded canvas and his shoes end at y717, slightly back on the receding floor. His right hand still goes on the drive box. Restore rain and wet ground behind him, give his boots a short broken wet reflection, and completely preserve Eddington on the right.
Keep the same light, weather, line density, black-brown ink, and warm cream paper as the neighboring area of image 1. Tone entirely from tapered burin hatch lines, no washes, blur, stipple, grain, airbrushing, text, border, or new figures.
```

## Post-processing

2026-12-02 06:20:19 JST. Pillow cropped the 1536×1024 output at (80, 128, 1456, 896). The crop registered directly to the original. Thirty-two named landmark templates on the saved JPEG matched within 2.24 px. The third edit supplied the weather, fixed features, and Eddington working from the trestle rung. Cottingham was traced from the second edit, resized to 209 px tall, and positioned beside the drive box. The second edit and original supplied the revealed background. The small fill uses drawn rain and hatched cuts, and the shadows use linework. The artwork retains its ink and cream-paper palette. Pillow saved at 1376×768, JPEG quality 94, 4:4:4.

The raw edits, guides, and registration evidence are in `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST`.

## edd-art revision

2026-12-02 06:29:07 JST. One built-in ImageGen edit. The first input was the right-hand crop of the PR’s arrival JPEG. The second was a head crop from `assets/art/portraits/eddington_engraving.jpg`.

```text
Precise localized edit of the FIRST image, a square close crop of the game's existing 1919 Príncipe camp copperplate. SECOND image is the canonical portrait of Arthur Eddington, a likeness reference only. Output exactly the first crop's composition, same frame and square aspect. Replace just the man and the immediate area of his boots. Explicitly remove both boots from the trestle crossbar, restore the crossbar behind him, and draw both boots planted on the wet earth at the height of the trestle feet, lower in the picture. He stands on the ground in front of the left half of the right-hand trestle, working at the plate holder with both hands. Standing upright, at working distance, slight right-facing three-quarter turn so the face is visible. Make his head distinctly match the portrait: clean-shaven, long narrow face with a high forehead, short neat swept-back hair with an evident receding temple, thin oval wire spectacles, dark three-piece suit with fitted waistcoat and tie. Longer, leaner proportions. In first image fractional positions: keep torso centered near (0.34, 0.32), head top near (0.40, 0.18), boots at y=0.81, hands at the left edge of the camera plate holder near (0.59, 0.26). The stance should read unmistakably grounded. Keep engraved rain, paper, ink and burin hatching. All fixed edges, equipment, crossbar geometry, camera, roof, posts and ground remain in register with the first image. No added objects. No changes to the frame.
```

The input crop covered native coordinates (865, 294) to (1233, 662) and was enlarged to 736×736. The edit was reduced to the native crop and blended only around the old and new silhouettes, hands, and restored rung. Both boots rest on wet ground in front of the trestle. Eddington’s upper torso mark centers at about (0.723, 0.539). The final JPEG is 1376×768, quality 95, 4:4:4. All 32 landmark offsets relative to the original remain within 2.24 px using the accepted plate as a registration reference. The built-in tool did not provide an API cost receipt for this edit.

The raw edit and revised check sheet are in `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/edd-art-revision`.

## edd-art scale correction

2026-12-02 06:35:18 JST. Built-in OpenAI ImageGen restored storm engraving behind the figure in one background-only edit, using matching crops from the prior arrival plate and original camp. The built-in tool did not report the model ID or API cost.

```text
Local restoration of the first square engraving, the actual storm plate. Keep absolutely the same framing and registration. Remove the man completely, including his reflection under his boots, and restore what he occludes. The second square image is the original 1919 camp plate at exactly the same size and crop. Use the second image strictly as a geometry reference for the telescope tube, right trestle (legs and crossbar), rear narrow post under the roof and tube band. Redraw the exposed details of that geometry using exactly the first image's storm light, rain lines, dense hatching, rain-dark ground, and wet puddle reflections. Continue straight mechanical edges cleanly across the removed figure. The restored rear narrow post joins the roof as in image 2. The lower puddles reflect equipment and wet ground only, with existing engraved ripple marks. Keep the roof, camera box (fully unchanged), posts, image edges, foliage and every pixel possible outside the man and reflection in the first image. No person, no washed gradients, no text, no border. Ink engraved cuts on cream paper. This will be used as the bare clean background underneath a smaller composite of the same person; exact layout across their old outline is critical.
```

Pillow traced and resized the likeness from the previous arrival JPEG and composited the background from ImageGen. The regenerated rear post and tube band were aligned to the original with a local mesh, and the edit was blended along the former silhouette, leaving the plate holder in place. Pillow made the broken wet-ground reflection and encoded the final 1376×768 JPEG at quality 95, 4:4:4. The figure measures 213 px at its half-opacity contour, from y=386 to y=599 (exclusive lower bound). Its boots contact the wet ground near y=599 and its hands reach the lower half of the box. The 32 landmarks, measured by gradient-template correlation with the preceding arrival plate and adjusted by its original offsets, remain within 2.24 px of the original.

The inputs, raw restoration and revised check sheet are in `/Volumes/KIOXIA/eddington-1919-cache/art-810/20261202-060401-JST/arrival-scale`.
