# Mercury apsis demonstrator

The gilt Sun stands on a fixed spindle at one focus of the ellipse. The
track and its brass apsidal diameter rotate together. The brass point
extends over the silver dial on the perihelion side. The blued index and
`NEWTON` engraving fix the zero reading. The dial is marked in **model
degrees**, with 1° cuts, longer 5° cuts and numbers at 15° intervals.

The crank's 18-tooth pinion drives a 54-tooth counterwheel. Its coaxial
16-tooth pinion drives the 80-tooth apsis wheel below the orbit wheel. One
crank turn advances the apsis 24°. The second mesh from the 54-tooth wheel
drives the 42-tooth orbit wheel. Its slotted arm carries a radially sliding
Mercury follower in the elliptical guide. The ellipse's eccentricity is
exaggerated to 0.47. The gear ratio is demonstrative, while Mercury's
observed anomalous advance is 43 arcseconds per century.

The model is in metres. On the imported glTF rig the four axle pivots
rotate about local +Y. For crank angle `c` in radians, the `gear` turns
`−c/3` and `perihelion_ring` turns `c/15`. Add `c×18/42 − c/15` to the
imported angle of its child `mercury_arm`. Set the radial distance of
`mercury_slider` along arm-local +Z to `0.145(1−e²)/(1+e cos θ)`, where
`e = 0.47` and `θ` is the arm's angle relative to the apsis. The preview
comparison turns the crank 1¼ revolutions and advances the index to 30°.

Generate the rig and preview stills from the repository root.

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup \
  --python-exit-code 1 --python v3/tools/blender_gen/orrery_b/generate.py -- \
  --model "$PWD/v3/assets/models/orrery_b.glb" --previews /absolute/preview/directory
```

Use either output argument by itself to regenerate just that deliverable.
