# Kit dialogue portrait

REL-05. Edd-art selected candidate 2 from three images made on 2026-12-01 JST with `openai-image`, model `gpt-image-2.6-sunburst`, 1024×1024, high quality, opaque. Kit's likeness is fictional and came from the text. The sole generation image input was [`assets/art/plates/cambridge_tribunal.jpg`](../plates/cambridge_tribunal.jpg.md), for engraving style. The ungraded candidate is `/Volumes/KIOXIA/eddington-1919-cache/director/rel05-kit/kit-2.jpg`.

## Verbatim prompt

> Create a square head-and-shoulders dialogue portrait of Kit for Eddington 1919. The supplied Cambridge tribunal engraving is a style reference only. Invent a new face solely from the description and do not use any person in the reference as a likeness.
> 
> Kit is a fictional Cambridge student of about 20, c. 1918–19. He is clean-shaven, with thin round wire spectacles, short wavy dark hair swept back, and a straight nose. He wears an off-white collared shirt, dark tie, charcoal V-neck knit sweater, and mid-brown tweed jacket. Turn his head three-quarters toward screen left with his gaze slightly up and to the left. His expression is quiet and earnest.
> 
> Render the bust as a late-Victorian copperplate print in black-brown ink on warm cream paper. Set it inside a soft engraved oval of fine horizontal hatching that fades into plain cream paper. Use fine stipple on the face, finely engraved contours, and cross-hatching in the cloth. Keep the head and shoulders readable at small dialogue-bar size. Square 1024 × 1024 composition, no text, no border, no frame.

## Pillow finishing

The generated RGB PNG was saved as JPEG at quality 95 with 4:4:4 chroma. The grade starts from that JPEG. Paper was sampled by taking the channel medians of the four 64×64 corner squares of `assets/art/portraits/eddington_engraving.jpg`, yielding RGB (252, 235, 210). Pillow converted Kit to 8-bit luminance and applied three linearly interpolated channel curves with round-to-nearest integer values. Input luminance and output RGB knots were:

| Luminance | RGB |
| --- | --- |
| 0 | (12, 11, 10) |
| 40 | (30, 27, 24) |
| 80 | (87, 80, 72) |
| 125 | (161, 151, 138) |
| 165 | (218, 203, 183) |
| 190 | (233, 217, 194) |
| 221 | (252, 235, 210) |
| 255 | (255, 242, 217) |

The curve output was saved as JPEG at quality 95 with 4:4:4 chroma and reopened for the local grade. For the oval wings, a second channel curve used `round(v + 0.56 * max(0, 1 - abs(v - 175) / 80) * (paper - v))` below the channel's paper value and identity above it. The curve was composited through two filled polygon selections with a 32 px Gaussian feather on the selection. Left vertices were (0,0), (273,0), (272,244), (285,395), (326,516), (304,548), (179,644), (0,703). Right vertices were (800,0), (1024,0), (1024,722), (893,665), (695,550), (727,460), (762,322), (798,230). The curves change levels without smoothing the stipple or engraved strokes. The graded JPEG is 1024×1024, quality 95, 4:4:4.
