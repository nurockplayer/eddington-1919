# Echoes of 1919

A standalone, post-game 3D museum set in a Victorian astronomical gallery.
Start it from the repository root with Godot 4.7.2 on a Forward+ capable
machine.

```sh
v3/showcases/epilogue_museum/play.sh
```

| Control | Action |
| --- | --- |
| 1–5 | Glide to a gallery camera |
| G | Focus the globe and illuminate the next expedition stop |
| Drag on the globe camera | Spin the globe and advance the itinerary |
| L | Cycle Traditional Chinese, English, Japanese and Simplified Chinese |
| Space | Start or stop the guided tour and cello–harp score |
| Esc | Close the gallery |

For a five-shot 1920 × 1080 PNG set, use
`v3/showcases/epilogue_museum/play.sh --capture-dir <path>`. The gallery closes
after saving the five named views.

The showcase loads the self-contained GLBs at launch. To rebuild them on the project Mac, use Blender
5.3 and the local Python with Pillow.

```sh
/opt/homebrew/bin/blender --background --python v3/showcases/epilogue_museum/tools/build_assets.py
```
