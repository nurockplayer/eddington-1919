# Ridge portraits

The observer (player) and Kit (companion) have separate real-time head assemblies. Both use [Vitruvian for CharMorph](https://github.com/Upliner/CharMorph-Vitruvian), based on Antonia Polygon. Sean Buckley and Olaf Delgado-Friedrichs are the principal authors. [The pinned source names contributors and declares CC0](https://github.com/Upliner/CharMorph-Vitruvian/blob/c252d1fc7f00ba59d87b66b3d32fa3471fc6ee44/config.yaml#L1-L4). The two designs are fictional. Neither requires an actor likeness or a paid service.

* In Blender, the eyes sit about 94 mm above the head pivot. Forward is −Y. Godot turns the glTF root 180° to face −Z. The accompanying mouth, eyelids and tear line are part of the performance mesh.
* The first six keys preserve the existing speech and emotion cues. Blink closes the actual eyelids. Each eye pivots around its own centre. Brow strips use the nearest underlying vertex for motion. Beard roots use barycentric weights.
* The 4096 px colour and height tiles become 2048 px albedo and tangent-space normals. The orbital map combines iris and sclera tiles with a painted limbus and pupil. The observer uses a skin roughness map, a four-density hair atlas and a fibre normal map. The eyelash strips deform with the lids, including during a blink. His eyes and hair use vertex colours to shade the eye corners and roots. Kit retains the previous groom. Cycles uses strands and subdivision.
* The GLBs contain the head assemblies only. Godot retains the 17-bone field rig, active hand grips and expedition equipment. The studio file includes a snapshot of the costume in a walking pose. Its facial keys can be edited. Rebuild to refit the high-resolution groom for a different expression. For animated playback use the GLB meshes in the game.

## Reproduction

Run from the repository root with Blender 5.3 and Godot 4.7. The Godot build uses the checked-in GLBs, with no network or Blender dependency. These commands are for rebuilding the assets. Use an empty build/hero/src directory for a fresh download. The texture processor uses OpenImageIO and NumPy from Blender's bundled Python.

```sh
tachi-run --host --cpu --memory 550m -- python3 tools/hero/fetch.py
tachi-run --host --cpu --memory 650m -- /Applications/Blender.app/Contents/Resources/5.3/python/bin/python3.13 tools/hero/maps.py
tachi-run --host --cpu --memory 1800m -- blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 -P tools/hero/export.py
tachi-run --host --cpu --memory 2350m -- godot --headless --path . --import
tachi-run --host --cpu --memory 1550m -- godot --headless --path . --script res://tools/hero/check.gd
tachi-run --host --cpu --memory 1800m -- godot --headless --path . --script res://tools/hero/wardrobe.gd
job-run --id "hero-$(date +%s)" -- tachi-run --heavy --host --cpu --memory 2400m --est 6m -- blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 -P tools/hero/studio.py -- save Observer Study 1080 16 portrait front profile full
```

Studio arguments are mode, actor (Observer or Kit), label, width, samples and one or more shots. Mode `cards` reimports the actual game GLB, `preview` builds the strand groom, and `save` also writes a packed Blender file with the first shot. Choose a fresh label for each run. Outputs go to build/hero. These are offline renders. See [RIDGE](../../docs/RIDGE.md) for the in-engine route tests.

## Field stills

Run wardrobe.gd again after changing the field rig. In addition to walking it captures the observer at the second chest tap and in a running stride. Each surface records the head mount, vertex colour and the deformed mesh. The camera restores world space and focuses on the near eye. Build the Opus56 scene from [the canopy instructions](../canopy/README.md) first. Only its Forest collection is appended.

Use one field shot per invocation with Observer. The first command saves a self-contained still scene. The second uses the actual head GLB with the game hair cards. Both use a Cycles lighting setup independent of the Godot renderer.

```sh
job-run --id "signal-$(date +%s)" -- tachi-run --heavy --host --cpu --memory 2800m --est 9m -- blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 -P tools/hero/studio.py -- save Observer Clearing 1376 20 signal
job-run --id "sprint-$(date +%s)" -- tachi-run --heavy --host --cpu --memory 2600m --est 6m -- blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 -P tools/hero/studio.py -- cards Observer Clearing 1184 12 sprint
```
