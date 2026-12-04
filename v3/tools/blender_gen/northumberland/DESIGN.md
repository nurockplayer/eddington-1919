# Northumberland equatorial

- Plate XIX, Fig. 67 gives the long silhouette, both bearing positions, and the tube between the two polar trusses. The northern support is the pair of edge-on timber deals in independent brick piers and their cast triangle (II, XII Fig. 36, X Figs. 37–38). The south support follows VII Fig. 27 and X Fig. 31, with an inclined stone under the adjusting plate and journal.
- Plates IX–X give the six sockets and iron end polygons, and the 5 ft 5 in racked equatoreal circle at the south end. Plate XIII gives the two triangular prisms, tapered 21 ft 2 in fir poles, three-inch thrust braces, split iron tension straps, and the cast declination saddle.
- Plate XIV, Figs. 44 and 47–48 give the four-plank tube with chamfered octagonal ends and the declination rod, rack and graduated arc at the observer. Plate XV, Figs. 56–57 gives the adjustable three-cock lens cell. The Cauchoix doublet has 295 mm clear aperture and a 5.94 m nominal focal length.
- Plate XVI, Fig. 55 gives the brass breech, rack focus, wire-micrometer position circle, and the offset finder with 2¾ in aperture and 28½ in focal length. The short dew cap is a conjectural dark metal sleeve.
- Plate XIX was read from the Cambridge scan, and the remaining part details follow Airy's written plate descriptions. The pier margins, dark tube finish, exact fitting dimensions, declination circle at the trunnion and two simplified, enlarged eye-end readers are reconstructed. Airy describes a declination arc and rods and a separate hour-angle handle, so the eye-end dials are a legibility choice for Act 1. The GLB carries the controls as geometry. It depicts the hour circle clamped to the frame.

The Blender file axes are east +X, north +Y and up +Z. In the exported Godot hierarchy, rotate `polar_axis` about local +Y and `dec_axis` about local +X. Translate `eyepiece_focus` along its local Y for focus. The zero pose looks due south at altitude 37.8°. The Hyades still rotates both pivots to altitude 54.5°, azimuth 174.4°.

Wear is concentrated at the two tube grip zones, milled handwheel crests, ocular grip and circle rims.

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup --python-exit-code 1 --python v3/tools/blender_gen/northumberland/generate.py -- --output v3/assets/models/northumberland.glb
```

To render the three CPU stills, substitute `--previews <directory>` for `--output <file>` and launch the command through `job-run`.

[Airy's text and plate descriptions](https://www.polyomino.org.uk/northumberland-telescope/1844book/) · [Cambridge University Library, Plate XIX](https://www.repository.cam.ac.uk/items/c2fb921f-4591-4f6d-8a55-849e8e34f261)
