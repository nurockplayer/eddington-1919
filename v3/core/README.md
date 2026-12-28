# Cinema core and hero model stage

Acts can apply the rig to their own `Environment` and install the returned
`CameraAttributesPractical` on a `WorldEnvironment` or `Camera3D`.

```gdscript
const Cinema := preload("res://v3/core/rendering/cinema_rig.gd")

world.camera_attributes = Cinema.apply(world.environment, Cinema.Tier.BASELINE)
Cinema.configure_lights(working_light, sky_light)
Cinema.configure_bounce(bounce_light)
```

| Forward+ setting | Baseline (mid GPU) | High |
| --- | --- | --- |
| Tonemap and exposure | AgX, 1.0 fixed, no DOF | Same |
| Glow | Additive, 0.24 intensity, 3.4 HDR threshold, whole-frame bloom off | Same |
| Volumetric fog | 0.001 density, 8 m length | 0.002 density, 8 m length |
| SSAO | On, 0.25 m radius, 1.5 intensity | Same |
| SSIL | Off | On, 0.8 m radius, 0.5 intensity |
| SSR | Off | On, 48 steps |

Use `enable_emissive_glow(material, color)` for the diamond ring, inner corona
and filament. In a custom shader, put those emitters above the same HDR
threshold. Godot extracts glow by pixel brightness, so keep ordinary lighting,
reflections and emissions under 3.4 at the shared exposure. Keep shafts local
to an authored light source and the surface that stops them.

The working spotlight copies the bench's authored tint `(1.0, 0.81, 0.58)`,
1.95 energy, 0.67 m range, 57° cone and 0.55 cone falloff. `2650 K` names
the look. The bench bounce uses `(1.0, 0.85, 0.69)` at 0.21, with a 0.47 m
range and no specular. The act owns the light transforms. The stage positions
the key above the framed bounds and extends its range when the model's floor
shadow needs a larger pool. The stage uses the bench's Night environment
with glow off and a 9000 K directional fill at 0.35 for the open ground.

## Capture

From the repo root, submit the bench comparator to the Mac GPU queue:

```sh
job-run --id v3-core-cap -- tachi-run --heavy --host -- ~/.local/bin/python3 tools/windowed_capture.py \
  --wall-seconds 600 --first-frame-seconds 120 \
  --expect 1:wide.png --expect 1:arm_length.png --expect 1:three_quarter.png \
  --expect '60:turntable_*.png' --expect 1:index.md \
  "/Volumes/KIOXIA/eddington-1919-cache/v3-epic/core-$(TZ=Asia/Tokyo date +%Y%m%d-%H%M)" \
  res://v3/core/stage/capture.gd -- res://slice3d/scenes/comparator.tscn
```

Replace the final argument with a scene resource path or the absolute path to
a self-contained `.glb` model. The stage retains metre scale and places the
model's lowest vertex on the grey ground. Wide and three-quarter views show the whole object.
The detail view puts the camera 0.60 m in front of the model bounds and
crops large models as a close-up would. Embedded cameras and lights are
removed from the judging scene. The stage uses no SSAO, SSIL, SSR or haze.

The launcher uses a window at fixed 60 fps with always-on-top. Each attempt
contains three native 1920×1080 PNGs plus `turntable_000.png` through
`turntable_059.png`. Play the turntable at 10 fps for one six-second revolution.
`index.md` records the command, pose, output pixels, settings and JST time.
The arm's-length measurements use 5×5 patches on the silver stripe and
near each lower ground edge, plus a count of pixels with any RGB channel at 255.
