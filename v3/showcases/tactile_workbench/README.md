# Eddington 1919 · Optical Craft Workbench

From the project root, run:

```sh
v3/showcases/tactile_workbench/play.sh
```

| View | Interaction |
| --- | --- |
| 0 · Overview | Click an instrument to inspect it, or click the field journal clasp. |
| 1 · Berlin letter | Press E or click the envelope to cut the wax and reveal the letter. |
| 2 · Micrometer | Scroll or press Q / E to focus the Hyades plate. |
| 3 · Metronome | Press Up / Down or T to move the tempo weight. |
| 4 · Morse key | Press Space or click to tap the contact. |
| 5 · Gravitometer | Press Left / Right or G to compare the two predictions. |

Esc closes the workbench. The selector buttons also work with the mouse.

Save six 1920 × 1080 PNGs using a Forward+ display:

```sh
v3/showcases/tactile_workbench/play.sh --capture-dir /absolute/output/path
```

Capture stops if any of the six destination PNGs already exists.

Regenerate the two original models and their embedded 2K PBR maps:

```sh
/opt/homebrew/bin/blender --background --python v3/showcases/tactile_workbench/tools/build_assets.py
```
