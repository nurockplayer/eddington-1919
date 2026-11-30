# Sobral square

Made for Eddington 1919 with `openai-image` and `gpt-image-2.6-sunburst` on 2026-12-01 04:07:35 JST. This is an imagined rendering of the eclipse camp in Sobral. The sole image input was `assets/art/plates/cambridge_tribunal.jpg`, used as a style reference for the engraving hand. The project generated that plate from a text prompt alone, as documented in its [provenance record](cambridge_tribunal.jpg.md). No archive scan or earlier Sobral draft was used.

Generated as a 1536×1024 opaque PNG at high quality. Pillow converted it to RGB, center-cropped it to 16:9, resampled to 1200×675 with Lanczos and saved it as JPEG at quality 94 with 4:4:4 chroma.

Prompt

> Create an original historical book plate of the main square of Sobral, Ceará, Brazil, in May 1919. Use the supplied Cambridge tribunal engraving only as a reference for the engraving hand: tapered burin lines, clean fine cross-hatching, and black-brown ink on warm cream paper. Invent the Sobral scene from this description. Use a late-Victorian copperplate intaglio style, with tones built by line density and open paper, no wash and no airbrush.
> 
> Show a wide, dry, open square at ground level. A white colonial church with one bell tower stands at the left. Low tiled whitewashed houses line the back. A large tree stands at the right. In the middle distance, show the British and Brazilian eclipse camp: canvas awnings on poles, packing crates, a coelostat mirror on a wooden stand, a long telescope tube on trestles, and two or three observers in light clothes and hats. Leave the foreground as bare earth. Keep every listed element inside the central 16:9 area of the landscape canvas, allowing the top and bottom to be cropped. No text, no lettering, no border, no frame.
