# v3 scene benchmark

Run from an imported project checkout. Create the output directory before the
queued GPU run so Godot can open its profile log.

```sh
output="/Volumes/KIOXIA/eddington-1919-cache/v3-epic/sprint-perf-$(TZ=Asia/Tokyo date +%Y%m%d-%H%M)"
mkdir "$output"
job-run --id sprint-perf-cap -- tachi-run --heavy --host -- godot --path . --resolution 1920x1080 --disable-vsync --always-on-top --render-thread safe --gpu-profile --log-file "$output/gpu.log" --script tools/perf/sweep.gd -- "$output"
```

The tool loads the project's normal title and the five scenes from the
director's manifest. Each repeat starts a fresh scene with the same tracking
move from its gameplay camera. Príncipe uses the scene's eclipse clock to
sample daylight, C2 ingress, and mid-totality in one repeat. English defaults
use a separate settings path in the output directory.

Each repeat measures the first forced draw, settles for 20 draws, then
samples for 22 seconds. Automatic drawing and VSync are disabled. Forced
draws skip presentation and the timing includes node processing for the
sampled frames. Draw calls and primitives count all rendered viewports.
Godot 4.7 Metal lacks GPU timestamps, so the GPU p95 is null there. With
`--gpu-profile`, each repeat also reports sampled render-pass CPU time
from Godot's timestamp markers. Render
pipeline caches can persist across scene loads and runs, so the first draw
and draw-time compilation counts describe the observed run.

`perf.json` contains individual repeats and their medians. `perf.md` has
the same summary with the longest frame observed across all repeats. A
compile hitch uses the slowest frame with a new draw-time pipeline compile
in that repeat. Repeats without a draw-time compile have null hitch values.

Pass `--headless` before `--script` and `--dry-run OUTPUT_DIR` after `--`
to exercise scene loading and write the report schema with null timings.
