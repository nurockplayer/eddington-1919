# Mercury demonstration orrery

The Sun sits at one focus of the slotted ellipse. The ellipse has a 156 mm
semimajor axis and eccentricity 0.2056. A radial arm carries Mercury on a
sliding shoe so the planet follows the guide as the arm turns. The axis of
the guide ends in a broad brass needle at perihelion. The fixed silver
Newton index marks the starting direction.

The crank's three equal wheels drive the arm at crank speed. A parallel
12:36 and 12:48 compound reduction rotates the ellipse and needle at one
twelfth crank speed. The silver dial reads mechanical degrees, with 1°
cuts, longer marks every 5° and 10°, and numerals every 30°. One crank
revolution shows 30° of demonstration sweep. The front plate gives the
physical excess over Newton, 43 arcseconds per century.

In Blender the axes are +Z and the GLB imports with +Y up. Apply crank
angle θ in radians to `crank` and `gear_orbit`, −θ to `gear`, and θ/12
to `perihelion_ring`. The child `mercury_arm` adds 11θ/12 to its rest
angle, and its child `mercury_slide` moves along local X to
`a * (1 - e²) / (1 + e * cos(f))`, where `f = −63° + 11θ/12`.
The Sun and the zero index stay fixed.

From the repository root, generate the model and a temporary preview scene.

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup --python-exit-code 1 --python v3/tools/blender_gen/orrery_a/generate.py -- v3/assets/models/orrery_a.glb --blend /tmp/orrery-a.blend
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b /tmp/orrery-a.blend --python-exit-code 1 --python v3/tools/blender_gen/orrery_a/preview.py -- <existing-output-dir> wide scale crank turned
```
