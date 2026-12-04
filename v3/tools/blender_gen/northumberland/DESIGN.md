# Northumberland equatorial

- Plate XIX, Fig. 67 gives the long silhouette, both bearing positions, and the tube between the two polar trusses. The northern support is the pair of edge-on timber deals in independent brick piers and their cast triangle (II, XII Fig. 36, X Figs. 37–38). The south support follows VII Fig. 27 and X Fig. 31, with an inclined stone under the adjusting plate and journal.
- Plates IX–X give the six sockets and iron end polygons, and the 5 ft 5 in racked equatoreal circle at the south end. Plate XIII gives the two triangular prisms, tapered 21 ft 2 in fir poles, three-inch thrust braces, split iron tension straps, and the cast declination saddle.
- Plate XIV, Figs. 44 and 47–48 give the four-plank tube with chamfered octagonal ends and the declination rod, rack and graduated arc at the observer. Plate XV, Figs. 56–57 gives the adjustable three-cock lens cell. The Cauchoix doublet has 295 mm clear aperture and a 5.94 m nominal focal length.
- Plate XVI, Fig. 55 gives the brass breech, rack focus, wire-micrometer position circle, and the offset finder with 2¾ in aperture and 28½ in focal length. The short dew cap is a conjectural dark metal sleeve.
- The GLB depicts the hour circle clamped to the frame. Its hour-angle scale is on the south circle, and the eye-end declination scale follows Airy's graduated arc and reading microscope. The sector and fixed index are enlarged for the player. The wire micrometer retains its separate position circle. Plate XVI's description does not specify the heads of the breech fasteners, so the model uses slotted screws. [Whipple Museum catalogue of the surviving breech and fittings](https://collections.whipplemuseum.cam.ac.uk/objects/15529/)

## Finish around 1918

- **Tube.** Airy's 1844 account, Plate XIV, describes four wooden planks. Cambridge's Institute of Astronomy identifies the tube wood as Norwegian fir. The period South Kensington Museum catalogue's *Great Refracting Telescope at Cambridge* entry describes the optics and omits the finish. Cambridge's east-side photograph is catalogued as undated and monochrome. The exact 1918 finish remains uncertain. Medium amber-brown varnished fir is the reconstruction, with the grain visible and the tube a step lighter than the oiled poles. [Airy, Plate XIV text](https://www.polyomino.org.uk/northumberland-telescope/1844book/) · [South Kensington Museum catalogue, p. 170](https://upload.wikimedia.org/wikipedia/commons/7/7c/Catalogue_of_the_Educational_Division_of_the_South_Kensington_Museum_%28IA_catalogueeducat00musegoog%29.pdf#page=170) · [Cambridge photo catalogue](https://www.ast.cam.ac.uk/facilities/library/pictures-photographs/telescopes-and-instruments) · [Cambridge instrument description](https://www.ast.cam.ac.uk/telescopes)
- **Piers.** Airy's Plate II description specifies brickwork, Roman cement for the two northern piers, and grouted brick below the southern inclined bearing stone. It gives no pier colour. Historic England records white brick on the original dome building, and Anne Cooper documents Cambridge's cream-coloured Gault brick. Pale buff brick is the reconstruction, with slightly darker recessed cement joints. [Airy, Plate II text](https://www.polyomino.org.uk/northumberland-telescope/1844book/) · [Historic England, Northumberland Dome](https://historicengland.org.uk/listing/the-list/list-entry/1126157) · [Anne Cooper, Cambridge Gault Brick](https://capturingcambridge.org/wp-content/uploads/2021/06/1315CCR100AMC217AnneCooper7.pdf#page=4)

The Blender file axes are east +X, north +Y and up +Z. In the exported Godot hierarchy, rotate `polar_axis` about local +Y and `dec_axis` about local +X. Translate `eyepiece_focus` along its local Y for focus. The zero pose looks due south at altitude 37.8°. The Hyades still rotates both pivots to altitude 54.5°, azimuth 174.4°.

Wear is concentrated at the tube grip zones, milled handwheel crests, and ocular grip. The breech retains tarnish at the screw seats and drawtube root, eight scan-derived wipe marks on the face, and three dents along the outer edge. Dark-filled engraved numerals use the bench's IM Fell English serif.

```sh
tachi-run --host -- nice -n 15 /opt/homebrew/bin/blender -b --factory-startup --python-exit-code 1 --python v3/tools/blender_gen/northumberland/generate.py -- --output v3/assets/models/northumberland.glb
```

To render the five CPU stills, substitute `--previews <directory>` for `--output <file>` and launch the command through `job-run`.

[Airy's text and plate descriptions](https://www.polyomino.org.uk/northumberland-telescope/1844book/) · [Cambridge University Library, Plate XIX](https://www.repository.cam.ac.uk/items/c2fb921f-4591-4f6d-8a55-849e8e34f261)
