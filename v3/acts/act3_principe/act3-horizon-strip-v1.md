# act3-horizon-strip-v1.png

Made by edd-art, 2026-12-06 16:56 JST. A texture for the far horizon of Act 3 at totality: the cloud bank's underside, the slit of amber light under it, the tatters and the rain. 1536×125, RGBA.

- Source: `act3-horizon-band-ref-v1.png` in this folder (made with openai-image; its prompt is `prompt-act3-horizon-band-ref-v1.txt` and its provenance file lies beside it). Rows 554–678 of it, the 125 rows above its sea horizon, full width.
- Tone: red × 0.95, green × 0.88, blue × 0.80, so that the dark cloud matches our bank, about (43, 49, 57); then a soft knee above 215 that keeps the peak at (228, 141, 72).
- Alpha: 0 at the top row rising to 1 over 55 rows; 0 at each end rising to 1 over 140 px. The bottom row is the sea horizon.
- Build script: `act3-horizon-strip-v1-build.py` (Pillow and numpy). It also writes the two mock frames.
- Size in the world: 46.5° of azimuth by 3.8° of height. The brightest place is at 56.5% of its width.
- Mock frames, the strip laid into captured stills of 4c392f4e: `act3-horizon-strip-v1-mock-sea.png` (sea outlook, 30°) and `act3-horizon-strip-v1-mock-wide.png` (wide, 60°). These are the targets for row B.
