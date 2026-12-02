# Sundy HD foreground foliage

Derived from batch‑1 ImageGen art by local super-resolution, 2026-12-01 JST.

Reference: [`sundy_panorama.png`](https://github.com/nurockplayer/eddington-1919/blob/311723818f7edda51bb515b33c1fc7b2160c7e21/assets/art/v3/sundy_panorama.png) and [`sundy_near.png`](https://github.com/nurockplayer/eddington-1919/blob/311723818f7edda51bb515b33c1fc7b2160c7e21/assets/art/v3/sundy_near.png), derived from the [batch 1 panorama prompt](https://github.com/nurockplayer/eddington-1919/blob/311723818f7edda51bb515b33c1fc7b2160c7e21/assets/art/v3/sundy_panorama.md#prompt).

## Post-processing

Ran [FSRCNN ×2 weights](https://github.com/Saafke/FSRCNN_Tensorflow/blob/master/models/FSRCNN_x2.pb), run locally through OpenCV `dnn_superres` 4.14.0. Resampled the batch‑1 foreground alpha in the same coordinate system and recovered leaf edges from the original panorama. Exported registered 3738 × 1684 RGBA.
