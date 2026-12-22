# Beyond the Clouds: 1919

Run the standalone Forward+ title screen from the repository root.

```sh
v3/showcases/title_cosmos_a/play.sh
```

- `L` cycles Traditional Chinese, English, Japanese and Simplified Chinese.
- `1`–`4` select the camera views. Move the pointer for camera parallax.
- `Enter` or **Begin Expedition** dives through the armillary. **Select Act** takes the same route to the selected act's title card. `Esc` returns to the title.
- **Soundscape** mutes or restores the synthesized cello and organ.

Capture four 1920×1080 PNGs with an offscreen SubViewport. Capture uses the installed Forward+ GPU driver. Godot's `--headless` dummy driver runs the verification script.

```sh
v3/showcases/title_cosmos_a/play.sh --capture-dir /tmp/title-cosmos
```

The lens samples a separate HDR viewport containing the 3D star field. The point-mass lens equation remaps those samples around the eclipse before the instrument and orbiting motes are composited. The Hyades arrangement and the visible rate of apsidal precession are illustrative.

The GLB ships with the showcase. Rebuild it with Blender 5.3.

```sh
/opt/homebrew/bin/blender --background --python v3/showcases/title_cosmos_a/tools/build_assets.py
```
