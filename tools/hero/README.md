# Ridge portraits

The observer (player) and Kit (companion) have separate real-time head assemblies. Both use [Vitruvian for CharMorph](https://github.com/Upliner/CharMorph-Vitruvian), based on Antonia Polygon. Sean Buckley and Olaf Delgado-Friedrichs are the principal authors. [The pinned source names contributors and declares CC0](https://github.com/Upliner/CharMorph-Vitruvian/blob/c252d1fc7f00ba59d87b66b3d32fa3471fc6ee44/config.yaml#L1-L4). [Grab3D Human Head](https://grab3d.com/models/anatomy/human-head/) supplies the second CC0 mesh. The source GLB also identifies its licence as CC0-1.0. The two designs are fictional. Neither requires an actor likeness or a paid service.

* In Blender, the eyes sit about 94 mm above the head pivot. Forward is −Y. Godot turns the glTF root 180° to face −Z. The accompanying mouth, eyelids and tear line are part of the performance mesh.
* `portrait.py` reshapes the cheek pads, jaw corners, brow, chin and nose in head space while preserving the eye sockets and lip closure. `polish()` evaluates a Catmull–Clark subdivision at rest and at each expression extreme, then keeps the original topology for enamel and individual lashes. Both actors have lashes that turn with the eyelids. The short hairs at the temples follow the actual scalp surface. The longer forelocks follow separate frontal curves for each parting.
* The first six keys preserve speech and emotion. Blink closes the lids and LookUp raises the upper lid and lashes. Each eye pivots around its own centre and converges at the subject distance. Small fixations move between a nearby speaker’s eyes and mouth. The lids trail the eyes, with closure overriding upward movement. Brow follicles are projected onto the finished skin and follow their triangles with barycentric weights. Individual hairs turn from vertical at the nose to a tapered arch. The beard retains the original seven channels.
* The 4096 px colour and height tiles become 2048 px albedo and tangent-space normals. The orbital map combines iris and sclera tiles with a painted limbus and pupil. Both actors use four densities of cutout hair in separate atlases with fibre normals. A handful of damp locks are projected onto each forehead. The observer's 2K head chart maps skin texels back to face positions. It places the under-eye folds, weathering, pores, sweat, lip furrows and low beard layer before generating his colour, normal and roughness maps. The longer moustache and stubble use tapered triangles and strips in Godot, with a separate strand treatment in Cycles. The eyelash strips deform with the lids, including during a blink. Vertex colours shade the hair roots and eye corners of both characters. The maps contain no painted catchlight. The curved cornea reflects the light in each scene, with a single softened specular reflection in Godot to keep the iris visible under the tent key. The studio shots `follow`, `lower` and `blink` exercise the lids.
* The second head contributes the frontal depth field and hair. `cast.py` pins both downloads by digest, registers the depth from chin to crown and segments the crop by pigment and position. `crown.py` resamples its silhouette, radius and colour in a continuous angular chart. The live head has a fitted underlayer with fine cutout fibres. Depth transfer leaves the eyelids and lip seal free to animate. The two banks of hair grow away from a mirrored parting. Locks have a shared curve and scattered ends. Shorter layers follow the sides and nape. The offline strand mode and the game cards use the same guides.
* The GLBs contain the head assemblies only. Godot fits MPFB 2.0.18's CC0 `rig.mixamo.json` to the expedition costume. The 52 source joints retain their hierarchy, with the `mixamorig:` namespace stripped. The arms are lowered and limb lengths fit the solver. Six extra half-angle joints support elbows, wrists and knees. Each palm and forearm share a continuous skinned surface. Distal phalanges curl during the grip. The game combines fitted field motion with its own procedural animation and IK. The cloth absorbs light unevenly at the shoulders, cuffs and knees through garment-local vertex colours. `weave.py` generates periodic shirting, herringbone and foulard patterns in garment UV space. The sleeve head reaches under the carrier strap. The rolled collar has a line of topstitching and each turn of the scarf has its own folds. The studio file includes a snapshot of the costume in a walking pose. Its facial keys can be edited. Rebuild to refit the high-resolution groom for a different expression. For animated playback use the GLB meshes in the game.

## Field motion

Download the following [Adobe Mixamo](https://www.mixamo.com/) motions on X Bot into `build/hero/mocap/`. Use default trim and parameters, root travel enabled (In Place off), FBX Binary without skin, 30 fps and no keyframe reduction. Keep these sources and the fitted library local. They are separate from the CC0 rig. See the [Adobe FAQ](https://helpx.adobe.com/creative-cloud/faq/mixamo-faq.html).

| File | Motion | Description | Source frames |
| --- | --- | --- | ---: |
| idle.fbx | Breathing Idle | Breathing Idle | 299 |
| walk.fbx | Walking | Male Standard Walk | 38 |
| run.fbx | Running | Running With Intention | 22 |
| jump.fbx | Unarmed Jump Running | Running Jump And Landing | 43 |

```sh
tachi-run --host --cpu --memory 1300m -- blender -b --factory-startup --disable-autoexec -t 4 --python-exit-code 1 -P tools/hero/mocap.py
```

This writes `v3/ridge/field_motion.tres` for the local game and subsequent exports. The fitter removes duplicate loop frames and aligns the left heel contacts. Each pose stores root offset, spine bend, and five controls per side in actor space. The controller drives stride phase by distance, holds the flight pose during long drops, mirrors the landing to the leading boot and yields to hand and foot constraints. No source FBX is packaged. Clean checkouts without this resource use the procedural gait. Run `EDD_REQUIRE_MOCAP=1 bash tools/ridge/verify.sh PATH_TO_APP` to require fitted motion in a release even when testing from a clean checkout.

## Reproduction

Run from the repository root with Blender 5.3 and Godot 4.7. The Godot build uses the checked-in GLBs, with no network or Blender dependency. These commands rebuild the assets. Wait for each job to finish before starting its dependent step. Use an empty build/hero/src directory for a fresh download. The texture processor uses OpenImageIO and NumPy from Blender's bundled Python.

```sh
tachi-run --host --cpu --memory 550m -- python3 tools/hero/fetch.py
tachi-run --host --cpu --memory 650m -- /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 tools/hero/maps.py
tachi-run --host --cpu --memory 1100m -- /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 tools/hero/cast.py
tachi-run --host --cpu --memory 640m -- /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 tools/hero/weave.py
job-run --id "hero-head-$(date +%s)" -- tachi-run --heavy --host --cpu --memory 3000m --est 6m -- blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 -P tools/hero/export.py
tachi-run --host --cpu --memory 2350m -- godot --headless --path . --import
tachi-run --host --cpu --memory 1550m -- godot --headless --path . --script res://tools/hero/check.gd
tachi-run --host --cpu --memory 1800m -- godot --headless --path . --script res://tools/hero/wardrobe.gd
job-run --id "hero-$(date +%s)" -- tachi-run --heavy --host --cpu --memory 2400m --est 6m -- blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 -P tools/hero/studio.py -- save Observer Study 1080 16 portrait front profile full
```

Studio arguments are mode, actor (Observer or Kit), label, width, samples and one or more shots. Mode `cards` reimports the actual game GLB, `preview` builds the strand groom, and `save` also writes a packed Blender file with the first shot. Choose a fresh label for each run. Outputs go to build/hero. These are offline renders. See [RIDGE](../../docs/RIDGE.md) for the in-engine route tests.

## Field stills

Run wardrobe.gd again after changing the field rig. In addition to walking it captures the observer at the second chest tap and in a running stride. Each surface records the head mount, vertex colour and the deformed mesh. The camera restores world space and focuses on the near eye. Build the Opus56 scene from [the canopy instructions](../canopy/README.md) first. Only its Forest collection is appended.

Use one field shot per invocation with Observer. The third shot uses the hand signal pose and a different expression under the last light before totality. The two closer shots place small water lenses on the evaluated pose for the still only. They mix 12% of the unfiltered Cycles sample back into the denoised result to hold fine strand detail. The first command saves a self-contained still scene. The second uses the actual head GLB with the game hair cards. Both use a Cycles lighting setup independent of the Godot renderer.

```sh
job-run --id "signal-$(date +%s)" -- tachi-run --heavy --host --cpu --memory 3100m --est 22m -- blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 -P tools/hero/studio.py -- save Observer Clearing 1376 16 signal
job-run --id "sprint-$(date +%s)" -- tachi-run --heavy --host --cpu --memory 2600m --est 6m -- blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 -P tools/hero/studio.py -- cards Observer Clearing 1184 12 sprint
job-run --id "umbra-$(date +%s)" -- tachi-run --heavy --host --cpu --memory 3100m --est 32m -- blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 -P tools/hero/studio.py -- save Observer Umbra 1280 24 umbra
```
