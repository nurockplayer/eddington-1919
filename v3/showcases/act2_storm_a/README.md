# RMS Anselm · North Atlantic, March 1919

Launch the cabin with `v3/showcases/act2_storm_a/play.sh` from the repository root. The launcher uses Godot 4.7 Forward+.

| Key | Action |
| --- | --- |
| 1 | Cabin wide and porthole storm |
| 2 | Porthole raindrops and lightning |
| 3 | Lensing comparator |
| 4 | Gimbal lantern and bulkhead |
| 5 | Atlantic chart and sextant |
| G | Slide the lens from Newton's 0.87″ to Einstein's 1.75″ and back |
| T | Fire the lightning and gust cue. Thunder follows after 1.2 seconds. |
| M | Reduce cabin pitch and roll |
| F12 | Save all five clean 1920×1080 PNGs in a new dated folder under `user://act2-storm-captures` and exit |

For a named output directory, run `v3/showcases/act2_storm_a/play.sh --capture-dir /absolute/path`. If the directory already contains a showcase PNG, the command reports the conflict and exits. The lensing comparator magnifies the deflection for visibility.

To regenerate the four GLBs and their embedded 2K PBR maps, run `/opt/homebrew/bin/blender --background --python v3/showcases/act2_storm_a/tools/build_assets.py` from the repository root. The maps pack occlusion, roughness and metallic in RGB order.
