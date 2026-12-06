# Mercury demonstration orrery

The Sun sits at one focus of the slotted ellipse. The 131 mm semimajor
axis and exaggerated eccentricity of 0.40 put the focus 52.4 mm from the
centre so the offset reads from the seat. A radial arm carries Mercury
on a sliding shoe so the planet follows the guide as the arm turns.
The guide ends in a fine blued-steel hand at perihelion. The fixed
silver Newton index marks the starting direction.

The crank's three equal wheels drive the arm at crank speed. A parallel
24:72 and 24:96 compound reduction rotates the ellipse and hand at one
twelfth crank speed. The silver dial reads mechanical degrees, with 1°
cuts, longer marks every 5° and 15°, and numerals every 15°. One crank
revolution shows 30° of demonstration sweep. The front plate gives the
physical excess over Newton, 43 arcseconds per century.

In Blender the axes are +Z and the GLB imports with +Y up. Apply crank
angle θ in radians to `crank` and `gear_orbit`, −θ to `gear`, and θ/12
to `perihelion_ring`. The child `mercury_arm` adds 11θ/12 to its rest
angle, and its child `mercury_slide` moves along local X to
`a * (1 - e²) / (1 + e * cos(f))`, where `f = −63° + 11θ/12`.
The Sun and the zero index stay fixed.

In Godot, instance `orrery_a.tscn` from this directory. It uses the
imported GLB and fades the engraved dial face as its projected diameter
falls from 700 to 550 px.

From the repository root, generate the model and a temporary preview scene.

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup --python-exit-code 1 --python v3/tools/blender_gen/orrery_a/generate.py -- v3/assets/models/orrery_a.glb --blend /tmp/orrery-a.blend
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b /tmp/orrery-a.blend --python-exit-code 1 --python v3/tools/blender_gen/orrery_a/preview.py -- <existing-output-dir> wide scale crank turned
```
